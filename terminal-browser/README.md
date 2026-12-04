# terminal-browser

Settings for terminal-browser, a Chromium browser that draws inside a terminal
pane. `symlinks.conf` links this folder to `~/.config/terminal-browser`.

`settings.json`:

- `render.presenter: patched` redraws only what changed. Since 0.15.4
  terminal-browser recognises Rex and picks this by itself; the setting keeps it
  on regardless.
- `render.fps: 60` caps the frame rate, which otherwise follows the display (up
  to 120 on a MacBook Pro). On 0.15.5, scrolling a long Wikipedia page, the pane
  got the full rate at 30, 45 and 60 fps. At 60 the gaps between frames stayed
  under 20 ms, and Rex, its server and the browser used about 345% CPU together
  while scrolling (188% at 30). The setting applies to running browsers at once.
- `telemetry.usage: off` turns off anonymous usage reporting. Crash reports
  (`telemetry.crashReports`) stay on.
- `window.transparent: on` lets the terminal's background show through pages
  that set no background colour.

Change a setting with `terminal-browser config` or by editing the file.

## Setting up a new Mac

```bash
brew install --cask terminal-browser
terminal-browser setup
```

`terminal-browser setup` installs its agent skill, which adds the link
`claude/skills/terminal-browser` in this repo. That link points into the
versioned Homebrew folder (`/opt/homebrew/Caskroom/terminal-browser/<version>`),
so run `terminal-browser setup` again after each upgrade, or the skill
disappears.

## Where things live

- Cookies and logins: `~/Library/Application Support/terminal-browser-58a67c5b`
- The daemon's socket: `~/.local/state/terminal-browser-58a67c5b/daemon.sock`

One daemon serves every browser. Each daemon takes the first profile folder that
no live daemon has locked, adding `-2`, `-3` and so on to the name. If several
browsers start at once with no daemon running, each starts its own, and all but
one end up in a fresh profile without your logins. `rex-resume` waits for the
first browser's daemon before starting the rest for this reason. To get back to
the main profile, quit every browser (`terminal-browser shutdown`), then open
one browser before the others.

In Rex, open pages in a tab of their own rather than a split; a split is too
narrow on a 14-inch screen. Typing `terminal-browser <url>` in a Rex pane
records the page so `rex-resume` can reopen it after a Rex restart (see
`rex/README.md`).
