local M = {}

M.background = os.getenv("DRACULA_BACKGROUND")
M.current_line = os.getenv("DRACULA_CURRENT_LINE")
M.gray = os.getenv("DRACULA_SELECTION")
M.foreground = os.getenv("DRACULA_FOREGROUND")
M.comment = os.getenv("DRACULA_COMMENT")
M.cyan = os.getenv("DRACULA_CYAN")
M.green = os.getenv("DRACULA_GREEN")
M.orange = os.getenv("DRACULA_ORANGE")
M.pink = os.getenv("DRACULA_PINK")
M.purple = os.getenv("DRACULA_PURPLE")
M.red = os.getenv("DRACULA_RED")
M.yellow = os.getenv("DRACULA_YELLOW")
M.white = os.getenv("DRACULA_WHITE")
M.black = os.getenv("DRACULA_BLACK")
M.gray = os.getenv("DRACULA_GRAY")
M.steel_gray = os.getenv("DRACULA_STEEL_GRAY")
M.dark_gray = os.getenv("DRACULA_DARK_GRAY")
-- Directories in oil and codediff, the same purple as eza/theme.yml's `directory`
M.directory = "#AE81FF"

return M
