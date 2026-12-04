import { expect, test } from 'claude-code/testing'

import { analyze } from './analyze'
import { categoryOf, lastLines, logPathFromCommand, median, runKeyOf } from './progress'

test('cargo test: progress from test … ok lines after running N tests', () => {
  const a = analyze('   Compiling foo v0.1.0\nrunning 4 tests\ntest a ... ok\ntest b ... FAILED\ntest c ... ignored\n')
  expect(a.n).toBe(3)
  expect(a.m).toBe(4)
  expect(a.phase).toBe('cargo test: 3/4')
  expect(a.errors).toBe(1)
})

test('cargo build phase with a crate count', () => {
  const a = analyze('   Compiling serde v1.0\n   Compiling tokio v1.38\n')
  expect(a.phase).toBe('building: tokio · 2 crates')
  expect(a.pct).toBeUndefined()
})

test('git push: percentage and (n/m)', () => {
  const a = analyze('Writing objects:  45% (9/20), 1.2 MiB')
  expect(a.pct).toBe(45)
  expect(a.n).toBe(9)
  expect(a.m).toBe(20)
})

test('several percentages on a line and vitest Duration are not progress', () => {
  expect(analyze('Duration  1.22s (transform 48%, import 37%)').pct).toBeUndefined()
  expect(analyze('cpu 30% mem 20%').pct).toBeUndefined()
})

test('vitest: passed and failed files', () => {
  const a = analyze(' ✓ src/a.test.ts (12 tests) 20ms\n ❯ src/b.test.ts (3 tests | 1 failed) 5ms\n')
  expect(a.phase).toBe('vitest: files ✓1 ✗1')
})

test('dev server: address and deploy steps', () => {
  expect(analyze('  - Local:        http://localhost:3000\n').url).toBe('http://localhost:3000')
  expect(analyze('ssh ok to http://localhost:3000 nothing').url).toBeUndefined()
  expect(analyze('==> Build\n==> Smoke test\nok').phase).toBe('Smoke test')
})

test('status: the last line without the exit mark', () => {
  expect(analyze('a\nb\n[exited with code 0]\n').status).toBe('b')
  expect(analyze('').status).toBeUndefined()
})

test('an [N/M] counter after cargo test wins', () => {
  const a = analyze('running 10 tests\ntest a ... ok\n[5/8] step')
  expect(a.n).toBe(5)
  expect(a.m).toBe(8)
})

test('lastLines: ANSI and \r', () => {
  expect(lastLines('\u001b[32mok\u001b[0m\nfoo\r50%\rbar\n\n')).toEqual(['ok', 'bar'])
})

test('command type', () => {
  expect(categoryOf('cd x && cargo test --all')).toBe('test')
  expect(categoryOf('npx vitest run a.test.ts')).toBe('test')
  expect(categoryOf('cargo clippy -- -D warnings')).toBe('build')
  expect(categoryOf('git push -q origin main')).toBe('git')
  expect(categoryOf('npm run dev')).toBe('dev')
  expect(categoryOf('DEPLOY_SERVER=x bash scripts/deploy.sh > l.log')).toBe('deploy')
  expect(categoryOf('ssh -o BatchMode=yes router uptime')).toBe('net')
  expect(categoryOf('npx tsx tools/skip-prewarm/prewarm.ts 21')).toBe('script')
})

test('command key for remembered durations', () => {
  expect(runKeyOf('cd /d/x && FOO=1 cargo test --workspace > /c/Temp/a.log 2>&1', 'D:/X')).toBe('d:/x::cargo test --workspace')
  expect(runKeyOf('npx vitest run', 'D:/X')).toBe('d:/x::npx vitest run')
  expect(runKeyOf('npx tsx a.ts 21 --dry-run | tail -5', 'D:/X')).toBe('d:/x::npx tsx a.ts 21 --dry-run')
  expect(runKeyOf('npx tsx p.ts --top 50 > x.log', 'D:/X')).not.toBe(runKeyOf('npx tsx p.ts 21 > x.log', 'D:/X'))
})

test('log path through a variable of the same command', () => {
  expect(logPathFromCommand('cd /d/p && S=/c/tmp/sp; npx tsx a.ts > $S/top.log 2>&1')).toBe('/c/tmp/sp/top.log')
  expect(logPathFromCommand('L="/c/a b"; cmd > "${L}/x.log"')).toBe('/c/a b/x.log')
  expect(logPathFromCommand('cmd > $UNKNOWN/x.log')).toBeUndefined()
  expect(logPathFromCommand('cmd > /c/plain.log')).toBe('/c/plain.log')
})

test('median', () => {
  expect(median([])).toBeUndefined()
  expect(median([5, 1, 3])).toBe(3)
  expect(median([4, 2, 8, 6])).toBe(5)
})
