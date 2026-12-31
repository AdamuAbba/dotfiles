---
name: create-comment
description:
  Fill in a comment on a GitHub issue or pull request conversation in
  terminal-browser, with the approved text and any images already uploaded into
  the comment box, so the user can review it and press Comment themselves. Use
  when the user asks to prefill, open or get a GitHub comment ready to post, or
  to "put the comment in the browser". Never posts the comment itself.
---

# Create comment

Get a GitHub comment ready to post and hand the last click to the user. The user
always presses **Comment** themselves. This skill never does.

## Hard limits

- Never post the comment: no `gh issue comment`, `gh pr comment` or `gh api`
  call that creates one, no `add_issue_comment` from the `github` MCP server,
  and no `terminal-browser action` that clicks **Comment**, presses Enter or
  Cmd+Enter in the box, or submits the form. Reading the page is fine.
- Fill only the new-comment box at the bottom of the page. Never touch an edit
  box on an existing comment, the title, labels, assignees or any other field.
- Never fill text the user hasn't approved in the chat.
- Uploading an image sends it to GitHub (user-attachments) before the user
  posts, and anyone with its URL can open it. Upload only the images the user
  approved for this comment.

## 1. Read and write

- Read the whole discussion first, as the global "Using GitHub" section says:
  every comment, and on a PR every review and inline thread, with images
  downloaded and looked at.
- Use the `human-readable` skill for the text.
- Mark each image's place with a placeholder line such as `IMG_MAILBOX`, and put
  the image's label above it in bold if the comment has several images.
- Save the text to `<scratchpad>/comment.md`, show it in the chat in a fenced
  `markdown` block with the image paths listed under it, and point out every
  `@mention`, since each one notifies that person. Then ask in text whether to
  go on, and end the turn with no picker, which would hide the draft. Go on only
  when the user's reply says to. If they ask for changes, show the new text the
  same way.

## 2. Open the page

Get a tab with `tb-github-tab.sh`. It reuses a tab in this session's browser
that already shows the page (reloaded, ignoring any `#issuecomment` anchor),
else loads the URL in a tab on the same repo, else opens a new tab. It never
touches a tab with text typed into a box. It prints the key, the tab id and
which of `reused`, `navigated` or `new` happened:

```sh
read -r K T HOW < <(~/.config/scripts/utils/tb-github-tab.sh "$REX_BLOCK" "https://github.com/OWNER/REPO/issues/N")
a() { terminal-browser action --browser "$K" --tab "$T" -- "$@"; }
```

Outside Rex, run `terminal-browser <url>` and use `--browser`/`--tab` from
`terminal-browser ls`.

## 3. Find the comment box

Check the user is signed in, then tag the empty new-comment box so later
commands can find it (GitHub's React ids such as `_r_f6_` change between loads):

```sh
a eval 'document.querySelector("meta[name=user-login]")?.content'
a eval '(() => { const ph=["Leave a comment","Use Markdown to format your comment"]; const ts=[...document.querySelectorAll("textarea")].filter(t => ph.includes(t.placeholder) && !t.value); const t=ts.at(-1); if(!t) return "none"; t.setAttribute("data-claude-comment",""); return ts.length+" match"; })()'
```

- No login: tell the user to sign in in that tab and reload it. Never type
  credentials.
- `none`: the box isn't empty (a draft the user started) or the issue is locked.
  Stop and tell the user; never overwrite their draft.

## 4. Fill the text

```sh
a fill '[data-claude-comment]' "$(cat <scratchpad>/comment.md)"
a eval 'document.querySelector("[data-claude-comment]").value.length'
```

The length is the file's size minus its trailing newline.

## 5. Upload the images

GitHub only turns an image into a link when it uploads the file. Paste each one
onto its placeholder: select the placeholder, then send a paste event carrying
the file. GitHub uploads it and replaces the selection with an
`<img ... src="https://github.com/user-attachments/assets/...">` tag.

```sh
paste_image() {  # PH=IMG_MAILBOX IMG=/path/to/file.png paste_image
  local b js
  b=$(base64 -i "$IMG" | tr -d '\n')
  js=$(cat <<EOF
(() => { const t=document.querySelector("[data-claude-comment]"); const i=t.value.indexOf("$PH"); if(i<0) return "no placeholder";
t.focus(); t.setSelectionRange(i, i+"$PH".length);
const s=atob("$b"); const u=new Uint8Array(s.length); for(let k=0;k<s.length;k++) u[k]=s.charCodeAt(k);
const f=new File([u], "$(basename "$IMG")", {type:"image/png"}); const dt=new DataTransfer(); dt.items.add(f);
t.dispatchEvent(new ClipboardEvent("paste", {clipboardData: dt, bubbles:true, cancelable:true}));
return "pasted " + f.size; })()
EOF
)
  a eval "$js"
}
```

Paste one image at a time and wait about 6 seconds for each upload. Then check
that no placeholder or `Uploading` line is left:

```sh
a eval 'document.querySelector("[data-claude-comment]").value.split("\n").filter(l=>/IMG_|Uploading|<img/.test(l)).map(l=>l.slice(0,90)).join("\n")'
```

Set `type` to match the file (`image/jpeg`, `image/gif`) when it isn't a PNG.

## 6. Hand over

Scroll the box into view, bring the page to the front of the browser, and switch
the Rex app to the browser's tab:

```sh
a eval 'document.querySelector("[data-claude-comment]").scrollIntoView({block:"center"})'
terminal-browser action --browser "$K" --tab "$T" --follow -- get url
W=$(terminal-browser ls --all --json | jq -r --arg key "$K" '.browsers[] | select(.key == $key) | .pane.tab')
~/.config/scripts/utils/rex-goto-window.sh "$REX_BLOCK" "$W"
```

Tell the user the comment is filled in, that the images are already uploaded,
and that **Preview** above the box shows how it will render. Then stop. Once the
user says it's posted, read the issue's comments with the `github` MCP server
and give the comment's link.
