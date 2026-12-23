-- ask_pick shows a list in the command palette and returns the answer. Rex refuses
-- rex.ui.pick in scripts run with `rex do`, so scripts/utils/rex-pick.sh asks through here.
rex.action({
  name = "ask_pick",
  title = "Pick from a List (for scripts)",
  args = { prompt = "object" },
  run = function(_, args)
    local answer, reason, detail = rex.ui.pick(args.prompt)
    return { answer = answer, reason = reason, detail = detail }
  end,
})
