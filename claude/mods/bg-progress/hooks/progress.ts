import type { Sample } from '../types'

/** The last counter like `[5623/6016]`, or percentage like `42%` / `42.5%`, in the text. */
export function parseProgress(text: string): { n?: number; m?: number; pct?: number } {
  let n: number | undefined
  let m: number | undefined
  let at = -1
  for (const x of text.matchAll(/\[\s*(\d+)\s*\/\s*(\d+)\s*\]/g)) {
    const a = Number(x[1])
    const b = Number(x[2])
    if (b > 0 && a <= b) { n = a; m = b; at = x.index ?? 0 }
  }
  let pct: number | undefined
  let pctAt = -1
  for (const x of text.matchAll(/(?<![\d.])(\d{1,3}(?:\.\d+)?)\s?%/g)) {
    const p = Number(x[1])
    if (p <= 100) { pct = p; pctAt = x.index ?? 0 }
  }
  if (n !== undefined && m !== undefined && at >= pctAt) return { n, m, pct: (n / m) * 100 }
  if (pct !== undefined) return { pct }
  if (n !== undefined && m !== undefined) return { n, m, pct: (n / m) * 100 }
  return {}
}

/** The file a command redirects stdout to (`> file`, `>> file`, `&> file`), if any. */
export function logPathFromCommand(command: string): string | undefined {
  let last: string | undefined
  for (const x of command.matchAll(/(?:^|[^\d>&])(?:&?>>?)\s*("([^"]+)"|'([^']+)'|([^\s;&|<>()]+))/g)) {
    const p = x[2] ?? x[3] ?? x[4]
    if (p && p !== '/dev/null' && !/^&\d$/.test(p)) last = p
  }
  return last === undefined ? undefined : expandVars(last, command)
}

/**
 * Fills in variables set earlier in the same command (`S=/tmp/x; … > $S/a.log`).
 * An unknown variable makes the path unusable: returns undefined.
 */
export function expandVars(path: string, command: string): string | undefined {
  const vars = new Map<string, string>()
  for (const x of command.matchAll(/(?:^|[\s;&|(])(?:export\s+)?([A-Za-z_][A-Za-z0-9_]*)=("([^"]*)"|'([^']*)'|([^\s;&|]*))/g)) {
    vars.set(x[1] as string, x[3] ?? x[4] ?? x[5] ?? '')
  }
  let unknown = false
  const out = path.replace(/\$\{([A-Za-z_][A-Za-z0-9_]*)\}|\$([A-Za-z_][A-Za-z0-9_]*)/g, (_m, a: string | undefined, b: string | undefined) => {
    const v = vars.get((a ?? b) as string)
    if (v === undefined) { unknown = true; return '' }
    return v
  })
  return unknown ? undefined : out
}

/** Where Claude Code says a background command's output goes, from the Bash result's text. */
export function outputPathOf(resultText: string | undefined): string | undefined {
  return resultText?.match(/Output is being written to: (.+?\.output)(?=[.\s]|$)/)?.[1]
}

/** A background command's output file beside the session's scratchpad folder: `<session>/tasks/<id>.output`. */
export function outputPathBeside(scratchpadDir: string, id: string): string {
  return `${scratchpadDir.replace(/\/+$/, '').replace(/\/[^/]*$/, '')}/tasks/${id}.output`
}

/** The exit code Claude Code appends to a background command's output. */
export function exitCodeOf(text: string): number | undefined {
  const all = [...text.matchAll(/\[exited with code (-?\d+)\]/g)]
  const lastMatch = all[all.length - 1]
  return lastMatch ? Number(lastMatch[1]) : undefined
}

const RATE_WINDOW_MS = 10 * 60_000

/** Rate (items per minute) over the last 10 minutes, and ETA in seconds. */
export function rateEta(samples: Sample[], m: number | undefined): { perMin?: number; etaS?: number } {
  const last = samples[samples.length - 1]
  const first = last && samples.find((s) => last.t - s.t <= RATE_WINDOW_MS)
  if (samples.length < 2 || !last || !first) return {}
  const dt = last.t - first.t
  const dn = last.n - first.n
  if (dt <= 0 || dn <= 0) return {}
  const perMin = (dn / dt) * 60_000
  const etaS = m !== undefined && m > last.n ? ((m - last.n) / perMin) * 60 : undefined
  return { perMin, etaS }
}

/** Adds a sample when the counter changed; keeps at most 200. */
export function pushSample(samples: Sample[], t: number, n: number): Sample[] {
  const prev = samples[samples.length - 1]
  if (prev && prev.n === n) return samples
  const next = prev && n < prev.n ? [] : [...samples]
  next.push({ t, n })
  return next.length > 200 ? next.slice(-200) : next
}

export function bar(pct: number, width = 20): string {
  const p = Math.max(0, Math.min(100, pct))
  const full = Math.round((p / 100) * width)
  return '█'.repeat(full) + '░'.repeat(width - full)
}

export function fmtDuration(sec: number): string {
  const s = Math.max(0, Math.round(sec))
  if (s < 60) return `${s}s`
  const mnt = Math.floor(s / 60)
  if (mnt < 60) return `${mnt}m ${s % 60}s`
  return `${Math.floor(mnt / 60)}h ${mnt % 60}m`
}

export function fmtRate(perMin: number): string {
  return perMin >= 10 ? `${Math.round(perMin)}/min` : `${perMin.toFixed(1)}/min`
}

export function clip(text: string, max: number): string {
  const t = text.replace(/\s+/g, ' ').trim()
  return t.length > max ? `${t.slice(0, max - 1)}…` : t
}

/** The last `max` non-empty output lines, without ANSI codes or carriage returns. */
export function lastLines(text: string, max = 40): string[] {
  const clean = text.replace(/\u001b\[[0-9;?]*[A-Za-z]/g, '')
  const out: string[] = []
  for (const raw of clean.split('\n')) {
    const line = (raw.split('\r').pop() ?? '').trimEnd()
    if (line.trim()) out.push(line)
  }
  return out.slice(-max)
}

export type Category = 'test' | 'build' | 'git' | 'dev' | 'deploy' | 'net' | 'script'

export const CATEGORY: Record<Category | 'agent', { color: string; tag: string }> = {
  test: { color: '#e5c07b', tag: 'test' },
  build: { color: '#61afef', tag: 'build' },
  git: { color: '#f0883e', tag: 'git' },
  dev: { color: '#98c379', tag: 'server' },
  deploy: { color: '#ff79c6', tag: 'deploy' },
  net: { color: '#abb2bf', tag: 'network' },
  script: { color: 'cyan', tag: 'command' },
  agent: { color: 'magenta', tag: 'agent' },
}

/** The command's type, from its text: sets the card's color and tag. */
export function categoryOf(command: string): Category {
  const c = command.toLowerCase()
  if (/deploy\.sh|\bdeploy\b|railway up|wrangler (deploy|publish)|vercel --prod/.test(c)) return 'deploy'
  if (/cargo (test|nextest)|\bvitest\b|npm (run )?test|pnpm (run )?test|playwright|pytest|\bjest\b|flutter test|dotnet test|go test|test:int|test:shell/.test(c)) return 'test'
  if (/npm run dev|pnpm (tauri )?dev|next dev|vite\b|tauri dev|serve\b|uvicorn|flask run/.test(c)) return 'dev'
  if (/cargo (build|clippy|check|run)|tauri build|npm run build|pnpm (run )?build|\btsc\b|gradlew? |flutter build|dotnet build|docker (build|compose)/.test(c)) return 'build'
  if (/\bgit (push|pull|fetch|clone|merge|rebase)\b|\bgh /.test(c)) return 'git'
  if (/\b(ssh|scp|rsync|curl|wget)\b/.test(c)) return 'net'
  return 'script'
}

/** Shorter time left: no seconds from 10 minutes up. */
export function fmtEta(sec: number): string {
  const s = Math.max(0, Math.round(sec))
  if (s < 600) return fmtDuration(s)
  const mnt = Math.round(s / 60)
  return mnt < 60 ? `${mnt}m` : `${Math.floor(mnt / 60)}h ${mnt % 60}m`
}

/**
 * The "same command" key for remembered durations: without `cd … &&`, environment variables,
 * redirects and temporary paths; the first 6 words, per working directory.
 */
export function runKeyOf(command: string, cwd: string): string {
  let c = command.trim()
  c = c.replace(/^(cd\s+("[^"]+"|'[^']+'|\S+)\s*(&&|;)\s*)+/, '')
  c = c.replace(/^((export\s+)?[A-Za-z_][A-Za-z0-9_]*=("[^"]*"|'[^']*'|\S*)\s+)+/, '')
  c = c.split(/\s(?:\d?>>?|&>|\*>|\|)\s?/)[0] ?? c
  // Arguments and numbers count: `prewarm.ts 21` and `prewarm.ts --top 50` are different runs.
  const words = c.split(/\s+/).filter((w) => w && !/[\\/]Temp[\\/]|scratchpad/i.test(w)).slice(0, 6)
  return `${cwd.toLowerCase()}::${words.join(' ')}`
}

/** The median of the last durations (seconds), or undefined. */
export function median(xs: number[]): number | undefined {
  if (!xs.length) return undefined
  const s = [...xs].sort((a, b) => a - b)
  const mid = Math.floor(s.length / 2)
  return s.length % 2 ? s[mid] : ((s[mid - 1] ?? 0) + (s[mid] ?? 0)) / 2
}

/** How many past durations to remember per command. */
export const DURATIONS_KEEP = 5

/** Silence longer than this counts as stalled. */
export const STALL_MS = 5 * 60_000

/** Appends a duration (seconds); keeps the last `DURATIONS_KEEP` and drops invalid values. */
export function pushDuration(list: number[] | undefined, sec: number, keep = DURATIONS_KEEP): number[] {
  const base = (list ?? []).filter((x) => Number.isFinite(x) && x >= 0)
  if (!Number.isFinite(sec) || sec < 0) return base.slice(-keep)
  return [...base, sec].slice(-keep)
}

/**
 * Estimates progress from the typical duration: the share of time elapsed, at most 99%
 * (never full until the command ends). `over`: already longer than usual.
 */
export function estimatePct(elapsedS: number, typicalS: number | undefined): { pct: number; over: boolean } | undefined {
  if (typicalS === undefined || !Number.isFinite(typicalS) || typicalS <= 0 || !Number.isFinite(elapsedS)) return undefined
  const e = Math.max(0, elapsedS)
  return { pct: Math.min(99, (e / typicalS) * 100), over: e > typicalS }
}

/** Whole minutes of silence once it reaches the threshold; otherwise undefined. */
export function stalledMinutes(now: number, lastChangeAt: number | undefined, thresholdMs = STALL_MS): number | undefined {
  if (lastChangeAt === undefined) return undefined
  const quiet = now - lastChangeAt
  return quiet >= thresholdMs ? Math.floor(quiet / 60_000) : undefined
}

/** A signature for noticing new output: the text's length and its last line. */
export function outputSig(text: string): string {
  const lines = text.trimEnd().split('\n')
  return `${text.length}:${(lines[lines.length - 1] ?? '').slice(-200)}`
}

/** Updates when the output last changed: a new signature restarts the count. */
export function trackChange(
  prev: { lastSig?: string; lastChangeAt?: number },
  sig: string,
  now: number,
  startedAt: number,
): { lastSig: string; lastChangeAt: number } {
  // First look: silence counts from the job's start.
  if (prev.lastSig === undefined) return { lastSig: sig, lastChangeAt: prev.lastChangeAt ?? startedAt }
  return sig === prev.lastSig ? { lastSig: sig, lastChangeAt: prev.lastChangeAt ?? startedAt } : { lastSig: sig, lastChangeAt: now }
}

/** The last segment of a path: `C:\a\proj\`, `/a/proj`, `"a b/proj/"` → `proj`. */
export function lastSegment(path: string): string {
  const parts = path.trim().replace(/^["']|["']$/g, '').split(/[\\/]+/).filter(Boolean)
  return parts[parts.length - 1] ?? ''
}

/** The command's project: the directory of a leading `cd X &&` (or `;`), else the session's working directory; its last segment. */
export function projectOf(command: string, cwd: string): string {
  const m = command.trim().match(/^cd\s+(?:\/d\s+)?("[^"]+"|'[^']+'|[^\s&;]+)\s*(?:&&|;)/)
  const target = m?.[1] ? lastSegment(m[1]) : ''
  if (target && target !== '.' && target !== '..' && target !== '~' && target !== '-' && !/^[A-Za-z]:$/.test(target)) return target
  return lastSegment(cwd) || cwd
}

/** Groups by project, in order of appearance; headers only when there is more than one project. */
export function groupByProject<T extends { project?: string }>(items: T[]): { project: string; items: T[]; showHeader: boolean }[] {
  const groups: { project: string; items: T[]; showHeader: boolean }[] = []
  for (const it of items) {
    const p = it.project ?? ''
    const g = groups.find((x) => x.project === p)
    if (g) g.items.push(it)
    else groups.push({ project: p, items: [it], showHeader: false })
  }
  if (groups.length > 1) for (const g of groups) g.showHeader = true
  return groups
}

/** plural(3, 'job', 'jobs') is 'jobs'. */
export function plural(n: number, one: string, many: string): string {
  return n === 1 ? one : many
}

/** Summary of running jobs: the mean percentage of those that have one, and the longest ETA. */
export function summarizeJobs(items: { pct?: number; etaS?: number }[]): { count: number; pct?: number; etaS?: number } {
  const pcts = items.map((x) => x.pct).filter((x): x is number => x !== undefined && Number.isFinite(x))
  const etas = items.map((x) => x.etaS).filter((x): x is number => x !== undefined && Number.isFinite(x))
  return {
    count: items.length,
    pct: pcts.length ? pcts.reduce((a, b) => a + b, 0) / pcts.length : undefined,
    etaS: etas.length ? Math.max(...etas) : undefined,
  }
}

/** The summary line above the prompt: "▶ 3 jobs · 62% · ~5m 0s". */
export function summaryLine(s: { count: number; pct?: number; etaS?: number }): string {
  const parts = [`${s.count} ${plural(s.count, 'job', 'jobs')}`, s.pct !== undefined ? `${Math.round(s.pct)}%` : '', s.etaS !== undefined ? `~${fmtEta(s.etaS)}` : '']
  return `▶ ${parts.filter(Boolean).join(' · ')}`
}

/** The label of the collapsed finished list: "✓ 4 done · ✗ 1 failed". Empty list, empty strings. */
export function doneSummary(items: { exitCode?: number }[]): { ok: string; fail: string } {
  const bad = items.filter((j) => j.exitCode !== undefined && j.exitCode !== 0).length
  const good = items.length - bad
  return {
    ok: good ? `✓ ${good} done` : '',
    fail: bad ? `✗ ${bad} failed` : '',
  }
}

/** Log text for the pane: no ANSI or carriage returns, no cut-off first line, at most `maxLines` lines. */
export function logLines(text: string, truncatedHead: boolean, maxLines = 2000): string[] {
  const clean = text.replace(/\u001b\[[0-9;?]*[A-Za-z]/g, '')
  const raw = clean.split('\n')
  if (truncatedHead) raw.shift()
  const out = raw.map((l) => (l.split('\r').pop() ?? '').trimEnd())
  while (out.length && !out[out.length - 1]) out.pop()
  return out.slice(-maxLines)
}

/** The first label that fits in `room` characters; an empty string if none does. */
export function fitFirst(candidates: string[], room: number): string {
  return candidates.find((c) => c.length <= room) ?? ''
}

/**
 * An agent's model label: a type like `opus-5.5-medium` already holds model and effort; otherwise
 * the call's overrides (`opus` + `high` → `opus-high`); undefined for a plain type without them.
 */
export function agentModelOf(type: string, model?: string, effort?: string): string | undefined {
  if (/^[a-z]+-\d+(\.\d+)?-(low|medium|high|xhigh|max)$/i.test(type) && !model && !effort) return type
  const parts = [model, effort].filter((x): x is string => typeof x === 'string' && x.length > 0)
  if (parts.length) return parts.join('-')
  return undefined
}
