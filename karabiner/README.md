# Karabiner-Elements

Karabiner-Elements key remapping. `symlinks.conf` links this folder to
`~/.config/karabiner`. Karabiner rewrites `karabiner.json` itself when you
change something in its settings window, so edits there land here too.

The Default profile has four rules:

- Caps Lock acts as Control when held and Escape when tapped
- Left Control and Caps Lock are swapped
- Hyper (Command, Control and Option together) is Right Command on the MacBook
  keyboard and Right Option on the two external keyboards
- Left Option and left Command are swapped on two external keyboards

`automatic_backups/` holds the copies Karabiner makes before it rewrites the
file. Git ignores it.

## Setting up a new Mac

```bash
brew install --cask karabiner-elements
```

Run `scripts/utils/symlinks.sh --create` before opening Karabiner the first
time, so it finds this config instead of writing a new one. Its first launch
then asks to approve its driver extension and for Input Monitoring; allow both
in System Settings.
