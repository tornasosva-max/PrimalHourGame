# Working on PRIMAL HOUR from another computer

## One-time setup (on each computer)
1. **GitHub Desktop**: install from https://desktop.github.com and sign in with your GitHub account.
2. **Roblox Studio**: install, sign in, and open the PRIMAL HOUR place (it's saved on Roblox).
3. **Studio MCP**: in Studio, turn on the MCP server (Assistant settings) so Claude Code can control
   Studio, and add `127.0.0.1:34872` to the HTTP domain allow list (Assistant Settings → MCP
   Permissions).
4. **Python**: install from https://www.python.org (tick "Add python.exe to PATH" / the `py` launcher).
5. **Claude Code**: install the Claude desktop app and sign in with the same Claude account.

## Get the game folder
- First time: GitHub Desktop → **File → Clone repository** → pick `PrimalHourGame` → choose a folder.
- Every time after that: open GitHub Desktop → **Fetch origin** → **Pull origin** before you start.

## Start working
1. Open the cloned folder in Claude Code (Code tab → choose the folder).
2. Say: "Read CLAUDE.md and PrimalHour/PROGRESS.md, start the sync server, then continue working
   on my game."
3. When you're done for the day, make sure everything is pushed: GitHub Desktop → **Commit to main**
   → **Push origin** (or ask Claude to do it if git is installed).

Only one computer should work on the game at a time; always pull before you start and push when you
finish, so the two never drift apart.
