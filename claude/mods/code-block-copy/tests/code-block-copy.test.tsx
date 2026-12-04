import { expect, test } from 'claude-code/testing'

import { splitFences } from '../hooks/fences'

const COMMENT = [
  '**`bitcoindrpc/src/lib.rs:123`**: add a testnet3 arm.',
  '',
  '```diff',
  '@@ -121,6 +122,7 @@ impl BitcoinRpcConfig {',
  '             bitcoin::Network::Bitcoin => base_dir.join(".cookie"),',
  '+            bitcoin::Network::Testnet => base_dir.join("testnet3").join(".cookie"),',
  '```',
].join('\n')

const REPLY = [
  'Comment 1 of 2:',
  '',
  '````markdown',
  COMMENT,
  '````',
  '',
  'Comment 2 of 2:',
  '',
  '```markdown',
  'non-blocking: a plain comment.',
  '```',
].join('\n')

const MESSAGE = {
  plugin: 'code-block-copy',
  component: 'AssistantMessage',
  requestId: 'message-1',
  props: { text: REPLY, isFirstOfReply: true },
} as const

test('an outer fence keeps the inner diff fence in its body', () => {
  const segments = splitFences(REPLY)
  const blocks = segments.filter(segment => segment.kind === 'code')

  expect(blocks.length).toBe(2)
  expect(blocks[0]).toEqual({
    kind: 'code',
    language: 'markdown',
    body: COMMENT,
    fenced: `\`\`\`\`markdown\n${COMMENT}\n\`\`\`\``,
  })
  expect(blocks[1]).toEqual({
    kind: 'code',
    language: 'markdown',
    body: 'non-blocking: a plain comment.',
    fenced: '```markdown\nnon-blocking: a plain comment.\n```',
  })
})

test('an unclosed fence runs to the end and its copy is closed', () => {
  const blocks = splitFences('Intro.\n\n```rust\nfn main() {}').filter(
    segment => segment.kind === 'code',
  )

  expect(blocks).toEqual([
    {
      kind: 'code',
      language: 'rust',
      body: 'fn main() {}',
      fenced: '```rust\nfn main() {}\n```',
    },
  ])
})

test('Copy puts the exact block body on the clipboard, on every surface', async ($, on) => {
  const copied: string[] = []
  on('ui.copy', (_, e) => {
    copied.push(e.text)
    return { value: { isCopied: true } }
  })

  for (const surface of ['terminal', 'desktop'] as const) {
    copied.length = 0
    const ui = await $.ui.mount({ ...MESSAGE, surface })

    await ui.press({ key: 'copy-0' })
    await ui.press({ key: 'copy-1' })
    expect(copied).toEqual([COMMENT, 'non-blocking: a plain comment.'])

    const rendered = await ui.findAll({ type: 'Markdown', text: /testnet3 arm/ })
    expect(rendered.length).toBe(1)
    expect((await ui.find({ type: 'Text', text: /^⏺$/ }))?.text).toBe('⏺')
    expect((await ui.findAll({ type: 'Text', text: /^─+$/ })).length).toBe(0)
    await ui.unmount()
  }
})

test('a block that is not markdown is drawn as its fenced block and copied with its fences, with no bullet past the first row', async ($, on) => {
  const copied: string[] = []
  on('ui.copy', (_, e) => {
    copied.push(e.text)
    return { value: { isCopied: true } }
  })

  const block = '```diff\n@@ -1,1 +1,1 @@\n-a\n+b\n```'
  const ui = await $.ui.mount({
    ...MESSAGE,
    props: { text: `Explanation to read, not copy.\n\n${block}`, isFirstOfReply: false },
    surface: 'terminal',
  })

  await ui.press({ key: 'copy-0' })
  expect(copied).toEqual([block])
  const drawn = await ui.findAll({ type: 'Markdown', text: block })
  expect(drawn.length).toBe(1)
  expect((await ui.findAll({ type: 'Text', text: /^⏺$/ })).length).toBe(0)
  await ui.unmount()
})

test('a reply without code blocks goes to the engine', async ($, on) => {
  on('ui.render', ($, e) => {
    const { Text } = $.ui.resolve(e)

    return <Text>engine</Text>
  })

  const ui = await $.ui.mount({
    ...MESSAGE,
    props: { text: 'No code here.', isFirstOfReply: true },
    surface: 'terminal',
  })

  expect((await ui.find({ type: 'Text', text: /engine/ }))?.text).toBe('engine')
  await ui.unmount()
})
