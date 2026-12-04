import { expect, test } from 'claude-code/testing'

import {
  agentModelOf, doneSummary, estimatePct, fitFirst, groupByProject, lastSegment, logLines, median, outputSig, plural, projectOf, pushDuration,
  stalledMinutes, summarizeJobs, summaryLine, trackChange,
} from './progress'

test('estimate from the typical duration: share, 99% cap, over', () => {
  expect(estimatePct(30, 120)).toEqual({ pct: 25, over: false })
  expect(estimatePct(120, 120)).toEqual({ pct: 99, over: false })
  expect(estimatePct(121, 120)).toEqual({ pct: 99, over: true })
  expect(estimatePct(600, 120)).toEqual({ pct: 99, over: true })
  expect(estimatePct(0, 120)).toEqual({ pct: 0, over: false })
})

test('no estimate without a typical duration or with invalid input', () => {
  expect(estimatePct(30, undefined)).toBeUndefined()
  expect(estimatePct(30, 0)).toBeUndefined()
  expect(estimatePct(30, -5)).toBeUndefined()
  expect(estimatePct(NaN, 10)).toBeUndefined()
  expect(estimatePct(-4, 10)?.pct).toBe(0)
})

test('stalled: not at 4:59 of silence, yes at 5:00', () => {
  expect(stalledMinutes(4 * 60_000 + 59_000, 0)).toBeUndefined()
  expect(stalledMinutes(5 * 60_000, 0)).toBe(5)
  expect(stalledMinutes(7 * 60_000 + 30_000, 0)).toBe(7)
  expect(stalledMinutes(1_000_000, undefined)).toBeUndefined()
  expect(stalledMinutes(10 * 60_000 + 5 * 60_000, 10 * 60_000)).toBe(5)
})

test('output tracking: a change restarts the count, a repeat does not', () => {
  const sig = outputSig('a\nb\n')
  const first = trackChange({}, sig, 1000, 500)
  expect(first).toEqual({ lastSig: sig, lastChangeAt: 500 })
  expect(trackChange(first, sig, 9000, 500)).toEqual({ lastSig: sig, lastChangeAt: 500 })
  const moved = trackChange(first, outputSig('a\nb\nc\n'), 9000, 500)
  expect(moved.lastChangeAt).toBe(9000)
  // same length but a different last line also counts as a change
  expect(outputSig('ab\nxy')).not.toBe(outputSig('ab\nxz'))
  expect(outputSig('')).toBe('0:')
})

test('summary: mean percentage of jobs that have one, and the longest ETA', () => {
  const s = summarizeJobs([{ pct: 20, etaS: 60 }, { pct: 80, etaS: 300 }, {}])
  expect(s).toEqual({ count: 3, pct: 50, etaS: 300 })
  expect(summarizeJobs([{}, {}, {}])).toEqual({ count: 3, pct: undefined, etaS: undefined })
  expect(summarizeJobs([{ pct: 0 }, { pct: 100 }, { etaS: 90 }]).pct).toBe(50)
})

test('summary line: plurals and skipped empty parts', () => {
  expect(summaryLine({ count: 3, pct: 62.4, etaS: 300 })).toBe('▶ 3 jobs · 62% · ~5m 0s')
  expect(summaryLine({ count: 5 })).toBe('▶ 5 jobs')
  expect(summaryLine({ count: 4, pct: 10 })).toBe('▶ 4 jobs · 10%')
  expect(summaryLine({ count: 3, etaS: 1200 })).toBe('▶ 3 jobs · ~20m')
  expect([0, 1, 2, 21].map((n) => plural(n, 'job', 'jobs'))).toEqual(['jobs', 'job', 'jobs', 'jobs'])
})

test('project: quoted cd, no cd, Windows and Unix, trailing slash', () => {
  expect(projectOf('cd /d/Projects/anime && npm test', '/x/other')).toBe('anime')
  expect(projectOf('cd "D:\\My Projects\\anime-site" && npm run build', 'C:\\w')).toBe('anime-site')
  expect(projectOf("cd 'C:/a/b c/' ; ls", '/x')).toBe('b c')
  expect(projectOf('cd /home/u/proj/ && make', '/x')).toBe('proj')
  expect(projectOf('npm test', 'D:\\Projects\\my-app')).toBe('my-app')
  expect(projectOf('npm test', '/home/u/app/')).toBe('app')
  expect(projectOf('echo cd /foo && x', '/home/u/app')).toBe('app')
})

test('project: cd to "..", "." or a drive root falls back to the working directory', () => {
  expect(projectOf('cd .. && ls', '/home/u/app')).toBe('app')
  expect(projectOf('cd . && ls', '/home/u/app')).toBe('app')
  expect(projectOf('cd C: && dir', '/home/u/app')).toBe('app')
  expect(lastSegment('C:\\a\\b\\')).toBe('b')
  expect(lastSegment('')).toBe('')
})

test('project groups: headers only with several projects', () => {
  const one = groupByProject([{ project: 'a' }, { project: 'a' }])
  expect(one.length).toBe(1)
  expect(one[0]?.showHeader).toBe(false)
  const many = groupByProject([{ project: 'a', id: 1 }, { project: 'b', id: 2 }, { project: 'a', id: 3 }])
  expect(many.map((g) => [g.project, g.items.length, g.showHeader])).toEqual([['a', 2, true], ['b', 1, true]])
  expect(groupByProject([])).toEqual([])
  expect(groupByProject([{}, { project: 'x' }]).length).toBe(2)
})

test('durations: at most 5, newest last, invalid ones dropped', () => {
  let l: number[] = []
  for (let i = 1; i <= 8; i++) l = pushDuration(l, i)
  expect(l).toEqual([4, 5, 6, 7, 8])
  expect(pushDuration(undefined, 12)).toEqual([12])
  expect(pushDuration([1, 2], NaN)).toEqual([1, 2])
  expect(pushDuration([1, NaN, 2], -3)).toEqual([1, 2])
  expect(median(pushDuration([10, 20, 30, 40, 50], 60))).toBe(40)
})

test('finished summary: done and failed counts', () => {
  expect(doneSummary([{ exitCode: 0 }, { exitCode: 0 }, {}, { exitCode: 0 }, { exitCode: 1 }])).toEqual({ ok: '✓ 4 done', fail: '✗ 1 failed' })
  expect(doneSummary([{ exitCode: 0 }])).toEqual({ ok: '✓ 1 done', fail: '' })
  expect(doneSummary([{ exitCode: -9 }, { exitCode: 2 }])).toEqual({ ok: '', fail: '✗ 2 failed' })
  expect(doneSummary([{ exitCode: 1 }, { exitCode: 1 }, { exitCode: 1 }, { exitCode: 1 }, { exitCode: 1 }]).fail).toBe('✗ 5 failed')
  expect(doneSummary([])).toEqual({ ok: '', fail: '' })
})

test('right label: the first that fits, else empty', () => {
  expect(fitFirst(['a very long label', 'short', 'ok'], 8)).toBe('short')
  expect(fitFirst(['longer'], 3)).toBe('')
  expect(fitFirst([], 10)).toBe('')
})

test('log: no ANSI or carriage returns, cut start dropped, tail within the limit', () => {
  expect(logLines('\u001b[32mok\u001b[0m\nprogress 50%\rprogress 100%\n\n', false)).toEqual(['ok', 'progress 100%'])
  expect(logLines('broken line\nwhole\n', true)).toEqual(['whole'])
  expect(logLines('a\nb\nc\nd', false, 2)).toEqual(['c', 'd'])
  expect(logLines('', false)).toEqual([])
  expect(logLines('x\n\n\n', false)).toEqual(['x'])
})

test('agent model label', () => {
  expect(agentModelOf('opus-5.5-medium')).toBe('opus-5.5-medium')
  expect(agentModelOf('fable-5.2-medium')).toBe('fable-5.2-medium')
  expect(agentModelOf('general-purpose', 'opus', 'medium')).toBe('opus-medium')
  expect(agentModelOf('general-purpose', 'sonnet')).toBe('sonnet')
  expect(agentModelOf('general-purpose')).toBeUndefined()
  expect(agentModelOf('Explore', undefined, 'high')).toBe('high')
  expect(agentModelOf('opus-5.5-medium', 'haiku')).toBe('haiku')
})
