import { expect, mock, test } from 'claude-code/testing'
import type { On } from 'claude-code'

import { outputPathBeside, outputPathOf } from './progress'

const OUT = '/private/tmp/claude-501/-Users-me-app/f17b/tasks/bfet6i440.output'

test('output path: read from the Bash result, or beside the scratchpad', () => {
  expect(outputPathOf(`Command running in background with ID: bfet6i440. Output is being written to: ${OUT}. You will be notified`)).toBe(OUT)
  expect(outputPathOf('done')).toBe(undefined)
  expect(outputPathOf(undefined)).toBe(undefined)
  expect(outputPathBeside('/private/tmp/claude-501/-Users-me-app/f17b/scratchpad', 'bfet6i440')).toBe(OUT)
})

/** A session whose one background command ends when `exit` is called. */
function world(on: On) {
  const clock = mock.clock(on)
  const panes = new Set<string>()
  let output = 'working\n'
  on('command.register', (_, e) => ({ value: { command: e.name } }))
  on('ui.open', (_, e) => { panes.add(e.id); return { value: { isPlaced: true } } })
  on('ui.close', (_, e) => { panes.delete(e.id); return { value: undefined } })
  on('ui.panes', () => ({ value: [...panes].map((id) => ({ id, title: id, isShown: true, isPlaced: true, isFocused: false })) as never }))
  on('session.start', (_, e) => ({ cwd: e.cwd }))
  on('session.cwd', () => ({ value: '/app' }))
  on('store.get', () => ({ value: undefined }))
  on('store.set', () => ({ value: undefined }))
  on('agent.list', () => ({ value: [] }))
  on('env.get', () => ({ value: '/home' }))
  on('fs.stat', () => ({ value: { size: output.length } as never }))
  on('fs.read', (_, e) => ({ value: e.path.endsWith('.json') ? '[]' : output }))
  on('command.run', () => ({ text: '' }))
  on('tool.call', (_, e) => e.tool === 'Bash' && e.command.startsWith('sleep')
    ? { result: { backgroundTaskId: 'bfet6i440' }, text: `Output is being written to: ${OUT}.` } as never
    : { result: {} } as never)
  return { clock, panes, exit: () => { output += '[exited with code 0]\n' } }
}

const START = { cwd: '/app', surface: 'terminal', isInteractive: true } as const

test('the pane opens for a background command only', async ($, on) => {
  const { panes, clock } = world(on)
  await $.session.start(START)
  await $.tool.call({ tool: 'Bash', command: 'ls' })
  await clock.advance(4000)
  expect([...panes]).toEqual([])
  await $.tool.call({ tool: 'Bash', command: 'sleep 60' })
  await clock.advance(0)
  expect([...panes]).toEqual(['bg-progress'])
})

test('a pane that opened by itself closes once its jobs are gone', async ($, on) => {
  const { panes, clock, exit } = world(on)
  await $.session.start(START)
  await $.tool.call({ tool: 'Bash', command: 'sleep 60' })
  await clock.advance(60_000)
  expect([...panes]).toEqual(['bg-progress'])
  exit()
  await clock.advance(8000)
  expect([...panes]).toEqual(['bg-progress'])
  await clock.advance(16_000)
  expect([...panes]).toEqual([])
})

test('a pane opened with /bg-pane stays, and so does one whose log is open', async ($, on) => {
  const { panes, clock, exit } = world(on)
  await $.session.start(START)
  await $.tool.call({ tool: 'Bash', command: 'sleep 60' })
  await clock.advance(4000)
  panes.add('bg-log')
  exit()
  await clock.advance(30_000)
  expect(panes.has('bg-progress')).toBe(true)
  panes.delete('bg-log')
  await clock.advance(4000)
  expect([...panes]).toEqual([])

  await $.command.run({ command: 'bg-pane', args: '' } as never)
  await clock.advance(30_000)
  expect([...panes]).toEqual(['bg-progress'])
})
