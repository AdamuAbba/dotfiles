import { atom, read, update } from 'claude-code'
import type { EngineInterface, Register } from 'claude-code'

import type { Job, LogTarget } from '../types'
import {
  bar, CATEGORY, categoryOf, clip, doneSummary, estimatePct, exitCodeOf, fitFirst, fmtDuration, fmtEta, fmtRate, groupByProject, lastLines, lastSegment,
  outputPathBeside, outputPathOf, logLines, logPathFromCommand, median, outputSig, projectOf, pushDuration, pushSample, rateEta, runKeyOf, stalledMinutes,
  agentModelOf, summarizeJobs, summaryLine, trackChange,
} from './progress'
import { analyze } from './analyze'

const jobs = atom({ plugin: 'bg-progress', key: 'jobs' } as const, [] as Job[])
const isHidden = atom({ plugin: 'bg-progress', key: 'isHidden' } as const, false)
const history = atom({ plugin: 'bg-progress', key: 'history' } as const, [] as Job[])
const openId = atom({ plugin: 'bg-progress', key: 'open' } as const, null as string | null)
/** Whose full log is open in the second pane. */
const logJob = atom({ plugin: 'bg-progress', key: 'logJob' } as const, null as LogTarget | null)
/** Whether the finished list is expanded (collapsed to one line by default). */
const doneOpen = atom({ plugin: 'bg-progress', key: 'doneOpen' } as const, false)
/** Whether the pane opened by itself: only then does it close by itself. */
const autoOpened = atom({ plugin: 'bg-progress', key: 'autoOpened' } as const, false)

const PANE = 'bg-progress'
const LOG_PANE = 'bg-log'
/** The "stalled" color, for the border and mark when output stops changing. */
const AMBER = '#d19a66'
const LOG_BYTES = 256 * 1024
const LOG_LINES = 1500
const PANE_TITLE = 'Background jobs'
const HISTORY_MAX = 20
const SPINNER = ['◐', '◓', '◑', '◒']

const POLL_MS = 2000
const TAIL_BYTES = 64 * 1024
const KEEP_DONE_MS = 15_000


let ticking = false
/** File size at the last poll: if unchanged, the tail isn't read or parsed again. */
const sizeSeen = new Map<string, number>()
/** The watch list is re-read every 10 s. */
let watchReadAt = 0
const WATCH_EVERY_MS = 10_000
/** An agent's model and effort from the Agent call: task description → "opus-5.5-medium". */
const agentModels = new Map<string, string>()
/** Subagents' latest actions: agent id → "Tool: what" lines. */
const agentActs = new Map<string, string[]>()
/** When an agent last did something: id → time; "stalled" counts from it. */
const agentActAt = new Map<string, number>()
/** Jobs running at the last poll: the log redraws with each poll only while its job runs. */
let liveIds = new Set<string>()

function actOf(tool: string, input: Record<string, unknown>): string {
  const pick = ['command', 'file_path', 'path', 'pattern', 'url', 'query', 'description', 'prompt', 'skill']
    .map((k) => input[k]).find((v) => typeof v === 'string' && v.trim()) as string | undefined
  const short = tool.startsWith('mcp__') ? tool.split('__').slice(1).join(':') : tool
  return pick ? `${short}: ${pick.replace(/\s+/g, ' ').trim()}` : short
}

async function tail($: EngineInterface, path: string): Promise<string> {
  try {
    const { size } = await $.fs.stat(path)
    const offset = Math.max(0, size - TAIL_BYTES)
    return await $.fs.read(path, { offset, length: size - offset }) as string
  } catch {
    return ''
  }
}

/** A file's tail up to `LOG_BYTES`: the text, and whether its start was cut. */
async function readTail($: EngineInterface, path: string): Promise<{ text: string; cut: boolean; size: number }> {
  try {
    const { size } = await $.fs.stat(path)
    const offset = Math.max(0, size - LOG_BYTES)
    const text = await $.fs.read(path, { offset, length: size - offset }) as string
    return { text, cut: offset > 0, size }
  } catch {
    return { text: '', cut: false, size: 0 }
  }
}

/** The output file where the Bash result didn't name it (another plugin answered the call). */
async function findOutput($: EngineInterface, id: string): Promise<string | undefined> {
  try {
    const { scratchpadDir } = await $.session.info()
    const p = scratchpadDir ? outputPathBeside(scratchpadDir, id) : undefined
    return p && (await $.fs.exists(p)) ? p : undefined
  } catch {
    return undefined
  }
}

/** The watched logs: `~/.claude/bg-progress-watch.json`, `[{ path, label }]`. */
async function watchFile($: EngineInterface): Promise<string> {
  const home = (await $.env.get('USERPROFILE')) ?? (await $.env.get('HOME')) ?? ''
  return `${home.replace(/[\\/]+$/, '')}/.claude/bg-progress-watch.json`
}

async function readWatch($: EngineInterface): Promise<{ path: string; label?: string }[]> {
  try {
    const raw = JSON.parse((await $.fs.read(await watchFile($))) as string) as unknown
    return Array.isArray(raw) ? raw.filter((x): x is { path: string; label?: string } => !!x && typeof x.path === 'string') : []
  } catch {
    return []
  }
}

async function addWatch($: EngineInterface, path: string, label?: string): Promise<void> {
  const list = (await readWatch($)).filter((w) => w.path !== path)
  list.push({ path, label })
  await $.fs.write(await watchFile($), JSON.stringify(list, null, 2))
}

/** A file's size, -1 if it can't be read. */
async function sizeOf($: EngineInterface, path: string): Promise<number> {
  try { return (await $.fs.stat(path)).size } catch { return -1 }
}

async function watchedJobs($: EngineInterface, known: Set<string>, now: number): Promise<Job[]> {
  const out: Job[] = []
  if (now - watchReadAt < WATCH_EVERY_MS) return out
  watchReadAt = now
  for (const w of await readWatch($)) {
    const id = `w:${w.path}`
    if (known.has(id)) continue
    out.push({ id, kind: 'shell', label: w.label || w.path.split(/[\\/]/).pop() || w.path, startedAt: now, logPath: w.path, samples: [] })
  }
  return out
}

/** Adds a successful run's duration to the stored `durations` (last 5 per command). */
async function recordDuration($: EngineInterface, runKey: string, sec: number): Promise<void> {
  try {
    const all = ((await $.store.get('durations')) ?? {}) as Record<string, number[]>
    await $.store.set('durations', { ...all, [runKey]: pushDuration(all[runKey], sec) })
  } catch { /* remembered durations are optional */ }
}

/** A new background command's card: run key, typical duration from past runs, project. */
async function newShellJob(
  $: EngineInterface,
  e: { command: string; description?: string },
  id: string,
  logPath: string | undefined,
  outPath: string | undefined,
): Promise<Job> {
  const now = await $.clock.now()
  const cwd = await $.session.cwd()
  const runKey = runKeyOf(e.command, cwd)
  let typicalS: number | undefined
  try {
    const all = (await $.store.get('durations')) as Record<string, number[]> | undefined
    typicalS = median(all?.[runKey] ?? [])
  } catch { /* no memory, no estimate */ }
  return {
    id,
    kind: 'shell',
    label: e.description || clip(e.command, 60),
    startedAt: now,
    logPath,
    outPath,
    category: categoryOf(e.command),
    samples: [],
    runKey,
    typicalS,
    project: projectOf(e.command, cwd),
  }
}

/** ■ Stop: TaskStop by the command's or agent's id, the outcome as a toast. */
async function stopJob($: EngineInterface, j: Job): Promise<void> {
  try {
    const r = await $.tool.call({ tool: 'TaskStop', task_id: j.id })
    if (r.deny) $.ui.toast(`Not stopped: ${clip(r.deny, 90)}`)
    else if (r.isError) $.ui.toast(`Not stopped: ${clip(r.text ?? 'error', 90)}`)
    else $.ui.toast(`Stopped: ${clip(j.label, 50)}`)
  } catch (err) {
    $.ui.toast(`Could not stop: ${clip(String(err), 90)}`)
  }
}

/** "Full log": remembers the job and opens the second pane, scrolled to the end. */
async function openLog($: EngineInterface, j: Job): Promise<void> {
  const target: LogTarget = { id: j.id, label: j.label, kind: j.kind, path: j.logPath ?? j.outPath, alt: j.logPath ? j.outPath : undefined }
  await update($, logJob, () => target)
  try {
    const r = await $.ui.open({ id: LOG_PANE, title: clip(j.label, 40), backgroundColor: 'transparent' })
    if (!r.isPlaced) { $.ui.toast('The log pane needs more room: widen the window'); return }
    $.clock.after(400, () => { void $.ui.scroll({ in: LOG_PANE, to: 'end' }).catch(() => undefined) })
  } catch (err) {
    $.ui.toast(`The log did not open: ${clip(String(err), 90)}`)
  }
}

/** Opens the pane for a background command, noting that nobody asked for it. */
async function autoOpen($: EngineInterface): Promise<void> {
  if (!(await $.ui.panes()).some((p) => p.id === PANE)) await update($, autoOpened, () => true)
  await $.ui.open({ id: PANE, title: PANE_TITLE, backgroundColor: 'transparent' })
}

/** Closes a pane that opened by itself once nothing is left in it, unless a log or the finished list is being read. */
async function autoClose($: EngineInterface): Promise<void> {
  if (!(await read($, autoOpened)) || (await read($, jobs)).length > 0 || (await read($, doneOpen))) return
  if ((await $.ui.panes()).some((p) => p.id === LOG_PANE)) return
  await update($, autoOpened, () => false)
  await $.ui.close({ id: PANE })
}

async function poll($: EngineInterface) {
  if (ticking) return
  ticking = true
  try {
    const now = await $.clock.now()
    const current = await read($, jobs)
    const known = new Set([...current, ...(await read($, history))].map((j) => j.id))
    const list = [...current, ...(await watchedJobs($, known, now))]
    const next: Job[] = []
    for (const j of list) {
      if (j.doneAt !== undefined) {
        if (now - j.doneAt < KEEP_DONE_MS) next.push(j)
        continue
      }
      if (j.kind === 'agent') {
        const acts = agentActs.get(j.id)
        const active = { ...j, lastChangeAt: agentActAt.get(j.id) ?? j.lastChangeAt ?? j.startedAt }
        next.push(acts?.length ? { ...active, lines: acts.slice(-40), status: acts[acts.length - 1] } : active)
        continue
      }
      const job: Job = { ...j }
      const isWatched = job.id.startsWith('w:')
      if (!job.outPath && !isWatched) job.outPath = await findOutput($, job.id)
      // The files didn't grow since the last poll: nothing new to read.
      const outSize = job.outPath ? await sizeOf($, job.outPath) : -1
      const logSize = job.logPath ? await sizeOf($, job.logPath) : -1
      const sizeKey = `${job.id}|`
      const unchanged = job.lastSig !== undefined && sizeSeen.get(`${sizeKey}o`) === outSize && sizeSeen.get(`${sizeKey}l`) === logSize
      sizeSeen.set(`${sizeKey}o`, outSize)
      sizeSeen.set(`${sizeKey}l`, logSize)
      if (unchanged) { next.push(job); continue }
      const out = job.outPath ? await tail($, job.outPath) : ''
      const log = job.logPath ? await tail($, job.logPath) : ''
      const src = log.trim() ? log : out
      const a = analyze(src)
      if (a.pct !== undefined) {
        job.pct = a.pct
        job.n = a.n
        job.m = a.m
        job.samples = pushSample(job.samples, now, a.n ?? a.pct)
      }
      // New output: a changed signature restarts the "no output" count.
      Object.assign(job, trackChange(job, outputSig(src), now, job.startedAt))
      job.phase = a.phase
      job.status = a.status
      job.url = a.url
      job.errors = a.errors
      const shown = lastLines(src)
      if (shown.length) job.lines = shown
      const code = exitCodeOf(out) ?? (isWatched ? exitCodeOf(log) : undefined)
      if (code !== undefined) { job.exitCode = code; job.doneAt = now }
      else if (a.killed) { job.exitCode = -9; job.doneAt = now }
      // A log without an exit mark is done once the script printed its summary.
      else if (isWatched && /^=== Summary/m.test(log)) job.doneAt = now
      // A finished log leaves the watch list, so it doesn't return once the history is cleared.
      if (isWatched && job.doneAt !== undefined && job.logPath) {
        const rest = (await readWatch($)).filter((w) => w.path !== job.logPath)
        try { await $.fs.write(await watchFile($), JSON.stringify(rest, null, 2)) } catch { /* not critical */ }
      }
      next.push(job)
    }
    // Agents: running ones get a line without a bar; finished ones leave after 15 s.
    try {
      const agents = await $.agent.list()
      const live = new Set<string>()
      const cwd = agents.length ? await $.session.cwd() : ''
      for (const a of agents) {
        if (a.status !== 'running' && a.status !== 'pending' && a.status !== 'waiting') continue
        live.add(a.id)
        if (!next.some((j) => j.id === a.id)) {
          next.push({ id: a.id, kind: 'agent', label: a.name ?? a.description ?? a.type, model: agentModels.get(a.description) ?? agentModelOf(a.type), startedAt: now, samples: [], project: lastSegment(cwd) || cwd })
        }
      }
      for (const j of next) if (j.kind === 'agent' && j.doneAt === undefined && !live.has(j.id)) j.doneAt = now
    } catch { /* no agent list: show only commands */ }
    const finished = next.filter((j) => j.doneAt !== undefined && list.find((o) => o.id === j.id)?.doneAt === undefined)
    // Successful runs save their durations, for the next run's "usually ~X".
    for (const j of finished) {
      if (j.kind === 'shell' && j.runKey && j.exitCode === 0 && j.doneAt !== undefined) await recordDuration($, j.runKey, (j.doneAt - j.startedAt) / 1000)
    }
    liveIds = new Set(next.filter((j) => j.doneAt === undefined).map((j) => j.id))
    if (finished.length) await update($, history, (h) => [...finished, ...h.filter((x) => !finished.some((f) => f.id === x.id))].slice(0, HISTORY_MAX))
    // Nothing before and nothing now: no write, so an idle session doesn't redraw.
    // A job added while this poll ran isn't in `current`, so it is kept.
    const seen = new Set(current.map((j) => j.id))
    if (current.length || next.length) await update($, jobs, (list) => [...next, ...list.filter((j) => !seen.has(j.id) && !next.some((n) => n.id === j.id))])
    await autoClose($).catch(() => undefined)
  } finally {
    ticking = false
  }
}


export const register: Register = (on) => {
  on('session.start', async ($, e, next) => {
    $.clock.every(POLL_MS, () => poll($))
    await $.command.register({ name: 'bg-progress', description: 'Show or hide the progress bars of background jobs' })
    await $.command.register({ name: 'bg-pane', description: 'Open the background jobs pane on the right' })
    await $.command.register({ name: 'bg-watch', description: 'Follow any log in the pane: /bg-watch <path> [label]' })
    return next(e)
  })

  on('command.run', { command: 'bg-watch' }, async ($, e) => {
    const m = e.args.trim().match(/^(?:"([^"]+)"|(\S+))\s*(.*)$/)
    const path = m?.[1] ?? m?.[2]
    if (!path) return { text: 'Usage: /bg-watch <path to log> [label]' }
    if (!(await $.fs.exists(path))) return { text: `No such file: ${path}` }
    await addWatch($, path, m?.[3]?.trim() || undefined)
    await update($, autoOpened, () => false)
    void $.ui.open({ id: PANE, title: PANE_TITLE, backgroundColor: 'transparent' })
    return { text: `Watching ${path}` }
  })

  on('command.run', { command: 'bg-pane' }, async ($) => {
    await update($, autoOpened, () => false)
    const r = await $.ui.open({ id: PANE, title: PANE_TITLE, backgroundColor: 'transparent' })
    return { text: r.isPlaced ? 'Background jobs pane open' : `The pane did not open: ${'reason' in r ? String(r.reason) : 'unknown reason'}` }
  })

  on('command.run', { command: 'bg-progress' }, async ($) => {
    const hidden = await update($, isHidden, (v) => !v)
    return { text: hidden ? 'Progress bars hidden' : 'Progress bars shown' }
  })

  on('tool.call', async ($, e, next) => {
    // An agent starting: model and effort from the call, by description, until it appears in the list.
    if (e.tool === 'Agent' && !e.agentId) {
      const input = ('input' in e && e.input && typeof e.input === 'object' ? e.input : e) as Record<string, unknown>
      const desc = typeof input.description === 'string' ? input.description : ''
      const label = agentModelOf(String(input.subagent_type ?? ''), input.model as string | undefined, input.effort as string | undefined)
      if (desc && label) agentModels.set(desc, label)
    }
    if (e.agentId) {
      const input = ('input' in e && e.input && typeof e.input === 'object' ? e.input : e) as Record<string, unknown>
      const list = agentActs.get(e.agentId) ?? []
      list.push(actOf(e.tool, input))
      agentActs.set(e.agentId, list.slice(-200))
      agentActAt.set(e.agentId, await $.clock.now())
    }
    return next(e)
  })

  on('tool.call', { tool: 'Bash' }, async ($, e, next) => {
    const r = await next(e)
    const id = r.result && !r.isError ? (r.result as { backgroundTaskId?: string }).backgroundTaskId : undefined
    if (id) {
      const job = await newShellJob($, e, id, logPathFromCommand(e.command), outputPathOf(r.text))
      await update($, jobs, (list) => [...list.filter((j) => j.id !== id), job])
      void autoOpen($).catch(() => undefined)
    }
    return r
  })

  on('ui.render', { component: 'AbovePrompt' }, async ($, e, next) => {
    const list = await read($, jobs)
    if (e.props.hasSurvey || list.length === 0 || (await read($, isHidden))) return next(e)
    const panes = await $.ui.panes()
    if (panes.some((p) => p.id === PANE && p.isShown && p.isPlaced)) return next(e)
    const { Box, Text } = $.ui.resolve(e)
    const now = await $.clock.now()
    const live = list.filter((j) => j.doneAt === undefined)
    // More than two running jobs: one summary line instead of a line each.
    const summary = live.length > 2
      ? summaryLine(summarizeJobs(live.map((j) => ({ pct: j.pct, etaS: rateEta(j.samples, j.m ?? (j.n === undefined ? 100 : undefined)).etaS }))))
      : undefined
    return (
      <Box flexDirection="column">
        {summary !== undefined && (
          <Text key="summary" color={live.some((j) => stalledMinutes(now, j.lastChangeAt) !== undefined) ? AMBER : undefined}>{summary}</Text>
        )}
        {list.map((j) => {
          const label = clip(j.label, 42).padEnd(42)
          if (j.doneAt !== undefined) {
            const ok = j.exitCode === undefined || j.exitCode === 0
            return (
              <Text key={j.id} color={ok ? 'green' : 'red'}>
                {ok ? '✓' : '✗'} {label} {ok ? 'done' : `exit ${j.exitCode}`} in {fmtDuration((j.doneAt - j.startedAt) / 1000)}
              </Text>
            )
          }
          if (summary !== undefined) return null
          const stallMin = stalledMinutes(now, j.lastChangeAt)
          if (j.pct === undefined) {
            return (
              <Text key={j.id} dimColor={stallMin === undefined} color={stallMin === undefined ? undefined : AMBER}>
                {stallMin !== undefined ? '⏸' : j.kind === 'agent' ? '◆' : '▶'} {label} running {fmtDuration((now - j.startedAt) / 1000)}{stallMin !== undefined ? ` · no output ${stallMin}m` : ''}
              </Text>
            )
          }
          const { perMin, etaS } = rateEta(j.samples, j.m ?? (j.n === undefined ? 100 : undefined))
          const count = j.n !== undefined && j.m !== undefined ? ` ${j.n}/${j.m}` : ''
          const tailText = [stallMin !== undefined ? `no output ${stallMin}m` : '', perMin !== undefined ? fmtRate(perMin) : '', etaS !== undefined ? `~${fmtDuration(etaS)}` : '']
            .filter(Boolean).join(' · ')
          return (
            <Text key={j.id}>
              {stallMin !== undefined ? '⏸' : '▶'} {label} <Text color={stallMin !== undefined ? AMBER : CATEGORY[j.kind === 'agent' ? 'agent' : (j.category ?? 'script')].color}>{bar(j.pct)}</Text> {j.pct.toFixed(j.pct < 10 ? 1 : 0)}%{count}
              {tailText ? <Text dimColor> · {tailText}</Text> : null}
            </Text>
          )
        })}
      </Box>
    )
  })

  on('ui.render', { component: 'Pane', requestId: PANE }, async ($, e) => {
    const { Box, Text, Button } = $.ui.resolve(e)
    const list = await read($, jobs)
    const opened = await read($, openId)
    const isDoneOpen = await read($, doneOpen)
    const toggle = (id: string) => update($, openId, (v) => (v === id ? null : id))
    const past = (await read($, history)).filter((h) => !list.some((j) => j.id === h.id))
    const now = await $.clock.now()
    const cols = Math.max(24, e.props.bodyColumns ?? 40)
    const inner = Math.max(10, cols - 8)
    const live = list.filter((j) => j.doneAt === undefined)
    const spin = SPINNER[Math.floor(now / POLL_MS) % SPINNER.length]
    const rows = e.viewport?.rows ?? 24
    const bodyRows = e.props.scroll?.bodyRows ?? rows
    const groups = groupByProject(live)
    const headerRows = groups.filter((g) => g.showHeader).length
    const detailRows = Math.max(5, Math.min(40, (e.props.scroll?.bodyRows ?? rows) - 12 - live.length * 6 - headerRows))
    const Lines = ({ lines, max, width }: { lines?: string[]; max: number; width: number }) => (
      <Box flexDirection="column" marginTop={1}>
        {!lines?.length && <Text dimColor>No output yet.</Text>}
        {(lines ?? []).slice(-max).map((l, i) => <Text key={`l${i}`} dimColor={i < Math.min(max, lines?.length ?? 0) - 1}>{clip(l, width)}</Text>)}
      </Box>
    )
    const logAvailable = (j: Job) => j.kind === 'agent' || !!(j.logPath ?? j.outPath)
    const shown = past.slice(0, 5)
    const ds = doneSummary(shown)

    const renderCard = (j: Job) => {
      const cat = CATEGORY[j.kind === 'agent' ? 'agent' : (j.category ?? 'script')]
      const elapsedS = (now - j.startedAt) / 1000
      const elapsed = fmtDuration(elapsedS)
      const stallMin = stalledMinutes(now, j.lastChangeAt)
      const stalled = stallMin !== undefined
      const stallText = stalled ? `no output ${stallMin}m` : ''
      const accent = stalled ? AMBER : cat.color
      const isOpen = opened === j.id
      const arrow = isOpen ? '▾' : '▸'
      // No real progress, but past runs are remembered: an estimated bar.
      const est = j.pct === undefined && j.kind === 'shell' ? estimatePct(elapsedS, j.typicalS) : undefined
      const pctValue = j.pct ?? est?.pct
      const pctText = j.pct !== undefined ? `${j.pct.toFixed(j.pct < 10 ? 1 : 0)}%` : est ? `~${Math.round(est.pct)}%` : ''
      const right = `${pctText ? `${pctText} ` : ''}${arrow}`
      const title = clip(j.label, Math.max(4, inner - 4 - right.length)).padEnd(Math.max(4, inner - 4 - right.length))
      const head = (
        <Button key={`t-${j.id}`} plain onPress={() => toggle(j.id)}>
          <Text color={accent}>{stalled ? '⏸' : spin}</Text> <Text bold>{title}</Text> <Text bold color={accent} dimColor={!!est}>{pctText}</Text>{pctText ? ' ' : ''}<Text dimColor>{arrow}</Text>
        </Button>
      )
      const canStop = !j.id.startsWith('w:')
      const actions = isOpen && (canStop || logAvailable(j)) ? (
        <Box gap={2} marginTop={1}>
          {canStop && (
            <Button key={`s-${j.id}`} plain onPress={() => stopJob($, j)}><Text color="red">■ Stop</Text></Button>
          )}
          {logAvailable(j) && (
            <Button key={`g-${j.id}`} plain onPress={() => openLog($, j)}><Text>Full log</Text></Button>
          )}
        </Box>
      ) : null
      if (pctValue === undefined) {
        const modelW = j.model ? j.model.length + 1 : 0
        const info = clip([`running ${elapsed}`, stallText, j.url ? `ready: ${j.url}` : '', (j.errors ?? 0) > 0 ? `errors ${j.errors}` : ''].filter(Boolean).join(' · '), inner - cat.tag.length - modelW - 3)
        return (
          <Box key={j.id} flexDirection="column" borderStyle="round" borderColor={accent} paddingX={1}>
            {head}
            <Text><Text color={accent}>{cat.tag}</Text>{j.model ? <Text color={accent} dimColor> {j.model}</Text> : null}<Text dimColor> · {info}</Text></Text>
            {(j.phase || j.status) && <Text color={j.url ? 'green' : undefined} dimColor={!j.url}>{clip(j.phase ?? j.status ?? '', inner)}</Text>}
            {actions}
            {isOpen && <Lines lines={j.lines} max={detailRows} width={inner} />}
          </Box>
        )
      }
      const { perMin, etaS } = est ? { perMin: undefined, etaS: undefined } : rateEta(j.samples, j.m ?? (j.n === undefined ? 100 : undefined))
      const filled = Math.round((Math.max(0, Math.min(100, pctValue)) / 100) * inner)
      const leftParts = [j.n !== undefined && j.m !== undefined ? `${j.n}/${j.m}` : '', (j.errors ?? 0) > 0 ? `errors ${j.errors}` : ''].filter(Boolean)
      const leftText = leftParts.length ? ` · ${leftParts.join(' · ')}` : ''
      const room = inner - cat.tag.length - leftText.length - 1
      const cands = est && j.typicalS !== undefined
        ? [
          [stallText, est.over ? 'longer than usual' : `usually ~${fmtEta(j.typicalS)}`, `running ${elapsed}`],
          [est.over ? 'longer than usual' : `usually ~${fmtEta(j.typicalS)}`, `running ${elapsed}`],
          [est.over ? 'longer than usual' : '', `running ${elapsed}`],
          [stallText],
          [`running ${elapsed}`],
        ]
        : [
          [stallText, perMin !== undefined ? fmtRate(perMin) : '', etaS !== undefined ? `~${fmtEta(etaS)}` : `running ${elapsed}`],
          [perMin !== undefined ? fmtRate(perMin) : '', etaS !== undefined ? `~${fmtEta(etaS)}` : `running ${elapsed}`],
          [stallText, etaS !== undefined ? `~${fmtEta(etaS)}` : ''],
          [etaS !== undefined ? `~${fmtEta(etaS)}` : ''],
        ]
      const rightText = fitFirst(cands.map((c) => c.filter(Boolean).join(' · ')), room)
      return (
        <Box key={j.id} flexDirection="column" borderStyle="round" borderColor={accent} paddingX={1}>
          {head}
          <Text>
            <Text color={accent} dimColor={!!est}>{'━'.repeat(filled)}</Text>
            <Text dimColor>{'─'.repeat(inner - filled)}</Text>
          </Text>
          <Box justifyContent="space-between">
            <Text><Text color={accent}>{cat.tag}</Text><Text dimColor>{leftText}</Text></Text>
            <Text dimColor>{rightText}</Text>
          </Box>
          {j.phase && <Text dimColor>{clip(j.phase, inner)}</Text>}
          {actions}
          {isOpen && <Lines lines={j.lines} max={detailRows} width={inner} />}
        </Box>
      )
    }

    return (
      <Box flexDirection="column" paddingX={1} height={bodyRows}>
        <Box justifyContent="space-between" marginBottom={1}>
          <Text bold>Background jobs</Text>
          <Text dimColor>{live.length ? `${live.length} running` : 'all quiet'}{past.length ? ` · ${past.length} done` : ''}</Text>
        </Box>

        <Box flexDirection="column" flexGrow={1}>
        {live.length === 0 && (
          <Box borderStyle="round" borderDimColor paddingX={1} marginBottom={1}>
            <Text dimColor>Nothing running. New background commands appear here.</Text>
          </Box>
        )}

        {groups.map((g) => (
          <Box key={`g-${g.project}`} flexDirection="column">
            {g.showHeader && <Text dimColor>{clip(`── ${g.project || 'no project'} `, inner + 2).padEnd(inner + 2, '─')}</Text>}
            {g.items.map(renderCard)}
          </Box>
        ))}

        </Box>

        {past.length > 0 && (
          <Button key="done-toggle" plain onPress={() => update($, doneOpen, (v) => !v)}>
            <Text>
              {ds.ok ? <Text color="green">{ds.ok}</Text> : ''}{ds.ok && ds.fail ? <Text dimColor> · </Text> : ''}{ds.fail ? <Text color="red">{ds.fail}</Text> : ''} <Text dimColor>{isDoneOpen ? '▾' : '▸'}</Text>
            </Text>
          </Button>
        )}
        {isDoneOpen && shown.map((j) => {
          const ok = j.exitCode === undefined || j.exitCode === 0
          const took = j.doneAt !== undefined ? fmtDuration((j.doneAt - j.startedAt) / 1000) : ''
          return (
            <Box key={j.id} flexDirection="column">
              <Box justifyContent="space-between">
                <Button key={`h-${j.id}`} plain dimColor={opened !== j.id} onPress={() => toggle(j.id)}><Text color={ok ? 'green' : 'red'}>{ok ? '✓' : '✗'}</Text> {clip(j.label, inner - 12)}</Button>
                <Text dimColor>{ok ? took : j.exitCode === -9 ? 'stopped' : `exit ${j.exitCode}`}</Text>
              </Box>
              {opened === j.id && logAvailable(j) && (
                <Button key={`hg-${j.id}`} plain onPress={() => openLog($, j)}><Text>Full log</Text></Button>
              )}
              {opened === j.id && <Lines lines={j.lines} max={detailRows} width={inner} />}
            </Box>
          )
        })}
      </Box>
    )
  })

  // The second pane: the chosen job's full log; the engine scrolls a body longer than the window.
  on('ui.render', { component: 'Pane', requestId: LOG_PANE }, async ($, e) => {
    const { Box, Text, Button } = $.ui.resolve(e)
    const target = await read($, logJob)
    if (!target) return <Box paddingX={1}><Text dimColor>Pick a job and press "Full log".</Text></Box>
    // Redraw with each poll only while the job runs, so a long tree isn't redrawn for nothing.
    if (liveIds.has(target.id)) await read($, jobs)
    const width = Math.max(20, (e.props.bodyColumns ?? 60) - 2)
    let lines: string[] = []
    let note = ''
    if (target.kind === 'agent') {
      const known = agentActs.get(target.id)
        ?? [...(await read($, jobs)), ...(await read($, history))].find((j) => j.id === target.id)?.lines
        ?? []
      lines = [...known]
      note = `${lines.length} actions`
    } else {
      let r = target.path ? await readTail($, target.path) : { text: '', cut: false, size: 0 }
      if (!r.text.trim() && target.alt) r = await readTail($, target.alt)
      lines = logLines(r.text, r.cut, LOG_LINES)
      note = r.cut ? `last ${Math.round(LOG_BYTES / 1024)} KB of ${Math.round(r.size / 1024)} KB · ${lines.length} lines` : `${lines.length} lines`
    }
    return (
      <Box flexDirection="column" paddingX={1}>
        <Box gap={2}>
          <Button key="log-top" plain onPress={() => $.ui.scroll({ in: LOG_PANE, to: 'start' })}><Text>▲ Top</Text></Button>
          <Button key="log-end" plain onPress={() => $.ui.scroll({ in: LOG_PANE, to: 'end' })}><Text>▼ End</Text></Button>
          <Button key="log-close" plain onPress={() => $.ui.close({ id: LOG_PANE })}><Text>✕ Close</Text></Button>
        </Box>
        <Text dimColor>{clip(`${target.label} · ${liveIds.has(target.id) ? 'running' : 'finished'} · ${note}`, width)}</Text>
        {lines.length === 0 && <Text dimColor>No output yet.</Text>}
        {lines.map((l, i) => <Text key={`L${i}`}>{clip(l, width)}</Text>)}
      </Box>
    )
  })
}
