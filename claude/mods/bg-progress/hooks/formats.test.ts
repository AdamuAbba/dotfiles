import { expect, test } from 'claude-code/testing'

import { analyze } from './analyze'

test('nextest: a test line gives n/m and a name, FAIL is an error', () => {
  const a = analyze('    Starting 2059 tests across 7 binaries (1521 tests skipped)\n        FAIL [   0.608s] ( 629/2059) omi-engines::tts_stream a_voice\n')
  expect(a.n).toBe(629)
  expect(a.m).toBe(2059)
  expect(a.phase).toBe('test: omi-engines::tts_stream')
  expect(a.errors).toBe(1)
})

test('nextest: summary', () => {
  const a = analyze('     Summary [  60.169s] 2059 tests run: 2056 passed, 3 failed, 31 skipped')
  expect(a.phase).toBe('result: ✓2056 ✗3 in 60.169s')
  expect(a.pct).toBe(100)
})

test('cargo: the Building bar and Finished', () => {
  expect(analyze('   Building [=======================> ] 950/957: mixtape').n).toBe(950)
  expect(analyze('    Finished `test` profile [unoptimized + debuginfo] target(s) in 12m 24s').phase).toBe('built (test) in 12m 24s')
  expect(analyze('    Finished 1 bundle at:').phase).toBe('done: 1 bundle')
})

test('cargo test result', () => {
  expect(analyze('test result: FAILED. 8 passed; 3 failed; 0 ignored').phase).toBe('test result: ✓8 ✗3')
})

test('vitest summary', () => {
  expect(analyze('      Tests  14 failed | 3224 passed | 20 skipped (3258)').phase).toBe('result: ✓3224 ✗14 of 3258')
})

test('Playwright: total and current test', () => {
  const a = analyze('Running 65 tests using 3 workers\n  ok 12 [chromium] › e2e/task.spec.ts:10:1 › task opens (1.2s)\n')
  expect(a.n).toBe(12)
  expect(a.m).toBe(65)
})

test('Gradle', () => {
  expect(analyze('> Task :app:testDebugUnitTest FAILED').errors).toBe(1)
  expect(analyze('BUILD SUCCESSFUL in 1m 2s').phase).toBe('built in 1m 2s')
})

test('vite and Next', () => {
  expect(analyze('✓ 606 modules transformed.').phase).toBe('vite: 606 modules')
  expect(analyze('✓ built in 8.72s').phase).toBe('vite: built in 8.72s')
  expect(analyze('Generating static pages (12/40)').n).toBe(12)
})

test('git: Updating files and rebase', () => {
  const a = analyze('Updating files:  10% (904/9036)')
  expect(a.n).toBe(904)
  expect(a.m).toBe(9036)
  expect(analyze('Rebasing (1/79)Rebasing (2/79)').n).toBe(2)
})

test('tqdm, pytest, frames', () => {
  expect(analyze('  1%|          | 1/160 [00:00<00:33,  4.69it/s]').m).toBe(160)
  expect(analyze('........ [ 92%]').pct).toBe(92)
  expect(analyze('frame 2400/2508  t=40.00s').n).toBe(2400)
})

test('pnpm, npm, killed, classifier denial', () => {
  expect(analyze('Progress: resolved 217, reused 26, downloaded 137, added 162, done').phase).toBe('pnpm: 217 packages, done')
  expect(analyze('added 78 packages in 6s').phase).toBe('npm: added 78')
  expect(analyze('x\n[killed]\n').killed).toBe(true)
  expect(analyze('Permission for this action was denied by the Claude Code auto mode classifier').phase).toBe('did not start: denied by the classifier')
})

test('false positives: CSS and diffs are not progress', () => {
  expect(analyze('  width: 100%;').pct).toBeUndefined()
  expect(analyze('+ opacity 50%').pct).toBeUndefined()
})
