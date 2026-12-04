import { expect, test } from 'claude-code/testing'

import { bar, exitCodeOf, fmtDuration, logPathFromCommand, parseProgress, pushSample, rateEta } from './progress'

test('the last [N/M] counter', () => {
  expect(parseProgress('[1/10] a\n[5623/6016] kodik e1099 → ok\n')).toEqual({ n: 5623, m: 6016, pct: (5623 / 6016) * 100 })
})

test('a counter above its total and a zero total are skipped', () => {
  expect(parseProgress('[3/5] ok [9/4] bad [1/0]')).toEqual({ n: 3, m: 5, pct: 60 })
})

test('a percentage after a counter wins', () => {
  expect(parseProgress('[1/10]\nDownloading 42.5%')).toEqual({ pct: 42.5 })
  expect(parseProgress('42%\n[2/4]')).toEqual({ n: 2, m: 4, pct: 50 })
})

test('a percentage above 100, and empty text', () => {
  expect(parseProgress('cpu 250%')).toEqual({})
  expect(parseProgress('')).toEqual({})
})

test('log path from a redirect', () => {
  expect(logPathFromCommand('npx tsx a.ts > /c/tmp/x.log 2>&1; echo exit=$?')).toBe('/c/tmp/x.log')
  expect(logPathFromCommand('cmd >> "C:/a b/log.txt"')).toBe('C:/a b/log.txt')
  expect(logPathFromCommand('cmd 2>&1 > /dev/null')).toBeUndefined()
  expect(logPathFromCommand('cmd 2>err.txt')).toBeUndefined()
  expect(logPathFromCommand('echo hi')).toBeUndefined()
})

test('exit code: the last one', () => {
  expect(exitCodeOf('x\n[exited with code 0]\n')).toBe(0)
  expect(exitCodeOf('[exited with code 1]\n[exited with code 3]')).toBe(3)
  expect(exitCodeOf('running')).toBeUndefined()
})

test('rate and ETA', () => {
  const s = [{ t: 0, n: 0 }, { t: 60_000, n: 100 }]
  expect(rateEta(s, 400)).toEqual({ perMin: 100, etaS: 180 })
  expect(rateEta([{ t: 0, n: 5 }], 10)).toEqual({})
  expect(rateEta([{ t: 0, n: 5 }, { t: 1000, n: 5 }], 10)).toEqual({})
})

test('rate window: the last 10 minutes', () => {
  const s = [{ t: 0, n: 0 }, { t: 20 * 60_000, n: 1000 }, { t: 25 * 60_000, n: 1100 }]
  expect(rateEta(s, undefined).perMin).toBe(20)
  const r = rateEta([{ t: 0, n: 0 }, { t: 15 * 60_000, n: 10 }, { t: 20 * 60_000, n: 60 }], undefined)
  expect(r.perMin).toBe(10)
})

test('samples: no repeats, reset when the counter goes back, at most 200', () => {
  expect(pushSample([{ t: 0, n: 1 }], 5, 1)).toEqual([{ t: 0, n: 1 }])
  expect(pushSample([{ t: 0, n: 9 }], 5, 2)).toEqual([{ t: 5, n: 2 }])
  let s: { t: number; n: number }[] = []
  for (let i = 0; i < 250; i++) s = pushSample(s, i, i)
  expect(s.length).toBe(200)
})

test('bar and duration', () => {
  expect(bar(50, 10)).toBe('█████░░░░░')
  expect(bar(150, 4)).toBe('████')
  expect(bar(-5, 4)).toBe('░░░░')
  expect(fmtDuration(45)).toBe('45s')
  expect(fmtDuration(125)).toBe('2m 5s')
  expect(fmtDuration(7800)).toBe('2h 10m')
})
