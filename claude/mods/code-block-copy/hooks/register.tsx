import type { Register } from 'claude-code'

import { splitFences } from './fences'

const MARKDOWN_LANGUAGES = ['markdown', 'md']

export const register: Register = on => {
  on('ui.render', { component: 'AssistantMessage' }, ($, e, next) => {
    const segments = splitFences(e.props.text)
    const hasCode = segments.some(segment => segment.kind === 'code')

    // Replies without code blocks are left to the engine untouched.
    if (!hasCode || e.props.isSummary) {
      return next(e)
    }

    const { Box, Button, Markdown, Text } = $.ui.resolve(e)
    let codeIndex = 0

    const children = segments.map((segment, index) => {
      if (segment.kind === 'prose') {
        return <Markdown key={`prose-${index}`} text={segment.text} />
      }

      const blockNumber = codeIndex
      codeIndex += 1
      const label = segment.language === '' ? 'text' : segment.language
      const isMarkdown = MARKDOWN_LANGUAGES.includes(segment.language)
      // A markdown block is a comment to paste as text, so its fences stay
      // behind; any other block is copied as a block, fences included.
      const copyText = isMarkdown ? segment.body : segment.fenced
      const copy = async (press: { surface: typeof e.surface }) => {
        const result = await $.ui.copy({
          text: copyText,
          surface: press.surface,
        })
        $.ui.toast(
          result.isCopied ? `Copied ${label} block` : `Could not copy ${label} block`,
        )
      }

      // A markdown block is drawn rendered; Copy still takes its raw source.
      // Any other block is drawn as the fenced block a reply would show, so
      // its colours come from the same highlighter, which takes a trimmed
      // diff hunk the strict diff view refuses.
      return (
        <Box
          key={`block-${index}`}
          flexDirection="column"
          borderStyle="round"
          borderDimColor
        >
          <Box flexDirection="row" justifyContent="space-between">
            <Text dimColor>{label}</Text>
            <Button
              key={`copy-${blockNumber}`}
              label="Copy"
              dimColor
              onPress={press => {
                void copy(press)
              }}
            />
          </Box>
          <Markdown text={isMarkdown ? segment.body : segment.fenced} />
        </Box>
      )
    })

    // The engine's own reply rows sit in a 2-column gutter that holds the
    // reply's opening bullet; this drawing replaces the row, so it keeps both.
    return (
      <Box flexDirection="row">
        <Box width={2} flexShrink={0}>
          <Text>{e.props.isFirstOfReply ? '⏺' : ' '}</Text>
        </Box>
        <Box flexDirection="column" flexGrow={1}>
          {children}
        </Box>
      </Box>
    )
  })
}
