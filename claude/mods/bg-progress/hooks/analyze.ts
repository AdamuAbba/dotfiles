import { clip, lastLines } from './progress'

export type Analysis = {
  n?: number
  m?: number
  pct?: number
  /** What is happening now: "build: serde", "test: foo", a deploy step. */
  phase?: string
  /** The last meaningful output line. */
  status?: string
  /** The address of a running dev server. */
  url?: string
  errors: number
  /** The process was killed (`[killed]`). */
  killed?: boolean
}

const CARGO_VERB: Record<string, string> = {
  Compiling: 'building', Checking: 'checking', Downloading: 'downloading', Downloaded: 'downloaded',
  Running: 'running', 'Doc-tests': 'doc tests', Updating: 'updating', Documenting: 'documenting',
}

type Prog = { n?: number; m?: number; pct: number }

function nm(n: number, m: number): Prog | undefined {
  return m > 0 && n >= 0 && n <= m ? { n, m, pct: (n / m) * 100 } : undefined
}

/**
 * Parses the tail of the output. Formats collected from 21,779 command outputs:
 * cargo/nextest/tauri, vitest, Playwright, Gradle, vite/Next, git, tqdm, pytest, ffmpeg,
 * pnpm/npm, docker, winget, plain scripts (`[N/M]`, `==>`). Progress is the last match
 * by position; summary lines set the phase.
 */
export function analyze(text: string): Analysis {
  const lines = lastLines(text, 600)
  const out: Analysis = { errors: 0 }
  let prog: Prog | undefined
  let progAt = -1
  let compiled = 0
  let vOk = 0
  let vFail = 0
  let testsTotal = 0
  let testsDone = 0
  let testsAt = -1
  let pwTotal = 0

  const setProg = (p: Prog | undefined, i: number) => { if (p) { prog = p; progAt = i } }

  lines.forEach((line, i) => {
    let x: RegExpMatchArray | null

    // Counters: plain scripts, docker `#5 [3/7]`, Playwright `[12/45]`.
    const br = [...line.matchAll(/\[\s*(\d+)\s*\/\s*(\d+)\s*\]/g)].pop()
    if (br) setProg(nm(Number(br[1]), Number(br[2])), i)

    // nextest: `PASS [ 0.6s] ( 629/2059) crate::test`, start and summary.
    if ((x = line.match(/^\s*(PASS|FAIL|SLOW|FLAKY|SIGABRT|SIGSEGV|LEAK|TIMEOUT)\s+\[\s*[\d.]+s\]\s+\(\s*(\d+)\s*\/\s*(\d+)\)\s+(\S+)/))) {
      setProg(nm(Number(x[2]), Number(x[3])), i)
      out.phase = `test: ${x[4]}`
      if (x[1] !== 'PASS' && x[1] !== 'SLOW' && x[1] !== 'FLAKY') out.errors++
    } else if ((x = line.match(/^\s*Starting (\d+) tests? across (\d+) binar/))) {
      setProg(nm(0, Number(x[1])), i)
      out.phase = `nextest: ${x[1]} tests, ${x[2]} binaries`
    } else if ((x = line.match(/^\s*Summary \[\s*([\d.]+)s\]\s+(\d+) tests? run: (\d+) passed(?:\s+\((\d+) flaky\))?(?:, (\d+) failed)?/))) {
      setProg(nm(Number(x[2]), Number(x[2])), i)
      out.phase = `result: ✓${x[3]}${x[5] ? ` ✗${x[5]}` : ''} in ${x[1]}s`
    }

    // cargo test: `running N tests` + `test … ok` lines, summary `test result:`.
    if ((x = line.match(/^running (\d+) tests?$/))) { testsTotal = Number(x[1]); testsDone = 0; testsAt = i }
    else if (testsAt >= 0 && /^test .+ \.\.\. (ok|FAILED|ignored)/.test(line)) testsDone++
    if ((x = line.match(/^test result: (ok|FAILED)\. (\d+) passed; (\d+) failed/))) out.phase = `test result: ✓${x[2]}${x[3] !== '0' ? ` ✗${x[3]}` : ''}`

    // cargo: the Building bar (via CR), phases, Finished, tauri bundles.
    if ((x = line.match(/Building \[[=> ]*\]\s*(\d+)\/(\d+)(?::\s*(.*))?/))) {
      setProg(nm(Number(x[1]), Number(x[2])), i)
      out.phase = `building${x[3] ? `: ${x[3]}` : ''}`
    } else if ((x = line.match(/^\s*(Compiling|Checking|Downloading|Downloaded|Running|Doc-tests|Updating|Documenting)\s+(\S+)/))) {
      if (x[1] === 'Compiling' || x[1] === 'Checking') compiled++
      const verb = CARGO_VERB[x[1] as string] ?? x[1]
      out.phase = x[1] === 'Compiling' || x[1] === 'Checking' ? `${verb}: ${x[2]} · ${compiled} crates` : `${verb} ${x[2]}`
    } else if ((x = line.match(/^\s*Finished (\d+) (bundles?|updater signatures?) at:/))) {
      out.phase = `done: ${x[1]} ${x[2]}`
    } else if ((x = line.match(/^\s*Finished `?(\w+)`? profile .*? in ([\dmhs. ]+)/))) {
      out.phase = `built (${x[1]}) in ${(x[2] as string).trim()}`
    } else if ((x = line.match(/^\s*(Running (?:beforeBuildCommand|beforeDevCommand|DevCommand|makensis)|Built application at)/))) {
      out.phase = clip(line.trim(), 80)
    }

    // vitest: files and summary.
    if ((x = line.match(/^\s*([✓✔]|[✗×❯])\s+\S+\.(?:test|spec)\.\w+.*\(\d+ tests?/))) {
      if (x[1] === '✓' || x[1] === '✔') vOk++
      else vFail++
      out.phase = `vitest: files ✓${vOk}${vFail ? ` ✗${vFail}` : ''}`
    } else if ((x = line.match(/^\s*Tests\s+(?:(\d+) failed \| )?(\d+) passed(?: \| (\d+) skipped)? \((\d+)\)/))) {
      out.phase = `result: ✓${x[2]}${x[1] ? ` ✗${x[1]}` : ''} of ${x[4]}`
    }

    // Playwright: `Running N tests using K workers`, lines `ok 12 [chromium] › …`, summary.
    if ((x = line.match(/^Running (\d+) tests? using (\d+) workers?/))) { pwTotal = Number(x[1]); setProg(nm(0, pwTotal), i) }
    else if (pwTotal && (x = line.match(/^\s*(ok|x|✓|✘)\s+(\d+) \[[\w-]+\] › (.+?)(?: \(([\d.]+m?s)\))?$/))) {
      setProg(nm(Number(x[2]), pwTotal), i)
      out.phase = `test: ${clip(x[3] as string, 60)}`
      if (x[1] === 'x' || x[1] === '✘') out.errors++
    }

    // Gradle.
    if ((x = line.match(/^> Task (:[\w:-]+)( FAILED)?/))) { out.phase = `gradle ${x[1]}`; if (x[2]) out.errors++ }
    else if ((x = line.match(/^BUILD (SUCCESSFUL|FAILED) in ([\dhms ]+)/))) out.phase = `${x[1] === 'SUCCESSFUL' ? 'built' : 'failed'} in ${(x[2] as string).trim()}`

    // vite / Next.
    if ((x = line.match(/^✓ (\d+) modules transformed/))) out.phase = `vite: ${x[1]} modules`
    else if ((x = line.match(/^✓ built in ([\d.]+m?s)/))) out.phase = `vite: built in ${x[1]}`
    else if (/^vite v[\d.]+ building/.test(line)) out.phase = 'vite: building'
    else if ((x = line.match(/Generating static pages \((\d+)\/(\d+)\)/))) { setProg(nm(Number(x[1]), Number(x[2])), i); out.phase = 'next: pages' }
    else if ((x = line.match(/✓ Compiled successfully in ([\d.]+m?s)/))) out.phase = `next: built in ${x[1]}`
    else if (/Creating an optimized production build|Collecting page data/.test(line)) out.phase = `next: ${clip(line.trim(), 60)}`

    // git: percentages with (n/m), and rebase.
    if ((x = line.match(/(Updating files|Counting objects|Compressing objects|Writing objects|Receiving objects|Resolving deltas):\s+(\d+)% \((\d+)\/(\d+)\)/))) {
      setProg(nm(Number(x[3]), Number(x[4])), i)
      out.phase = `git: ${x[1]}`
    }
    const rb = [...line.matchAll(/Rebasing \((\d+)\/(\d+)\)/g)].pop()
    if (rb) { setProg(nm(Number(rb[1]), Number(rb[2])), i); out.phase = 'git rebase' }

    // tqdm, pytest, ffmpeg, rendered frames.
    const tq = [...line.matchAll(/(\d{1,3})%\|[^|\n]*\|\s*(\d+)\/(\d+)\s*\[/g)].pop()
    if (tq) setProg(nm(Number(tq[2]), Number(tq[3])), i)
    if ((x = line.match(/\[\s*(\d{1,3})%\]\s*$/)) && Number(x[1]) <= 100) setProg({ pct: Number(x[1]) }, i)
    if ((x = line.match(/^\s*frame (\d+)\/(\d+)/))) setProg(nm(Number(x[1]), Number(x[2])), i)
    const ff = [...line.matchAll(/frame=\s*(\d+) fps=\s*([\d.]+).*?time=(\d+:\d+:\d+)/g)].pop()
    if (ff) out.phase = `ffmpeg: frame ${ff[1]}, ${ff[3]}`

    // Packages and installs.
    const pn = [...line.matchAll(/Progress: resolved (\d+), reused (\d+), downloaded (\d+), added (\d+)(, done)?/g)].pop()
    if (pn) out.phase = `pnpm: ${pn[1]} packages${pn[5] ? ', done' : ''}`
    if ((x = line.match(/^(added|removed|changed) (\d+) packages?/))) out.phase = `npm: ${x[1]} ${x[2]}`
    if ((x = line.match(/^(Found .* Version|Starting package install|Successfully installed|Successfully verified installer hash)/))) out.phase = `winget: ${clip(x[1] as string, 60)}`
    if ((x = line.match(/^#\d+ (DONE|CACHED)/))) out.phase = `docker: step ${x[1] === 'DONE' ? 'done' : 'cached'}`

    // A generic percentage: only when alone on its line, skipping summaries and CSS.
    const pcts = line.match(/(?<![\d.])\d{1,3}(?:\.\d+)?\s?%/g) ?? []
    if (!br && !tq && pcts.length === 1 && !/Duration|transform|coverage|cpu|mem|width|height|opacity|^[+-]/i.test(line)) {
      const p = Number((pcts[0] as string).replace(/[\s%]/g, ''))
      if (p <= 100 && i > progAt) {
        const pair = line.match(/\((\d+)\s*\/\s*(\d+)\)/)
        setProg(pair ? { n: Number(pair[1]), m: Number(pair[2]), pct: p } : { pct: p }, i)
      }
    }

    // Deploy steps.
    if ((x = line.match(/^\s*==>\s*(.+)$/))) out.phase = clip(x[1] as string, 80)

    // Dev server address.
    const url = line.match(/(https?:\/\/(?:localhost|127\.0\.0\.1|0\.0\.0\.0|\[::1?\])(?::\d+)?\S*)/)
    if (url && /(local|ready|listening|running|started|server)|➜/i.test(line.replace(url[1] as string, ''))) out.url = url[1]
    if (/^\s*✓ Ready in /.test(line) && !out.phase) out.phase = 'server ready'

    // Errors and refusals.
    if (/^\s*(error(\[E\d+\])?:|npm ERR!|ERR_PNPM|FAIL\s(?!\s*\[)|Error:)/.test(line) || /^test .+ \.\.\. FAILED/.test(line)) out.errors++
    if (/^\[killed\]\s*$/.test(line)) out.killed = true
    if (/denied by the Claude Code auto mode classifier|classifier gave no verdict/.test(line)) out.phase = 'did not start: denied by the classifier'
  })

  if (testsAt > progAt && testsTotal > 0) {
    prog = nm(testsDone, testsTotal)
    out.phase = `cargo test: ${testsDone}/${testsTotal}`
  }
  if (prog) { out.n = prog.n; out.m = prog.m; out.pct = prog.pct }

  const meaningful = lines.filter((l) => !/^\[(exited with code -?\d+|killed)\]\s*$/.test(l))
  const last = meaningful[meaningful.length - 1]
  if (last) out.status = last.trim()
  return out
}
