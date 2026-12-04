// Splits markdown into prose and fenced code blocks, following the
// CommonMark fence rules: a fence is 3+ backticks or tildes indented at most
// 3 spaces, and it closes only on a line of the same character, at least as
// long, with nothing after it but whitespace. That is what lets a ````markdown
// block hold ```diff blocks inside it.

export type Segment =
  | { kind: 'prose'; text: string }
  | { kind: 'code'; language: string; body: string; fenced: string }

const OPENING = /^ {0,3}(`{3,}|~{3,})(.*)$/

function closes(line: string, fence: string): boolean {
  const match = /^ {0,3}(`{3,}|~{3,})\s*$/.exec(line)
  return (
    match !== null &&
    match[1]!.charAt(0) === fence.charAt(0) &&
    match[1]!.length >= fence.length
  )
}

export function splitFences(text: string): Segment[] {
  const segments: Segment[] = []
  const lines = text.split('\n')
  let prose: string[] = []
  let index = 0

  while (index < lines.length) {
    const line = lines[index]!
    const opening = OPENING.exec(line)
    const info = opening?.[2] ?? ''
    const isFence =
      opening !== null && !(opening[1]!.startsWith('`') && info.includes('`'))

    if (isFence) {
      const fence = opening[1]!
      const body: string[] = []
      index += 1
      while (index < lines.length && !closes(lines[index]!, fence)) {
        body.push(lines[index]!)
        index += 1
      }
      // An unclosed fence runs to the end of the text; its copy closes it.
      const closing = lines[index] ?? fence
      index += 1

      if (prose.join('').trim() !== '') {
        segments.push({ kind: 'prose', text: prose.join('\n') })
      }
      prose = []
      segments.push({
        kind: 'code',
        language: info.trim().split(/\s+/)[0] ?? '',
        body: body.join('\n'),
        fenced: [line, ...body, closing].join('\n'),
      })
    } else {
      prose.push(line)
      index += 1
    }
  }

  if (prose.join('').trim() !== '') {
    segments.push({ kind: 'prose', text: prose.join('\n') })
  }

  return segments
}
