# claude-team-proxy

Claude Code on the company's Claude Team organisation where it is needed (customer data), and on your personal account everywhere else.

Despite the name there is no network proxy. Two small bash scripts pick which Claude Code profile starts, and check its login first.

## Install

```sh
git clone https://github.com/janwilmake/claude-team-proxy ~/claude-team-proxy && ~/claude-team-proxy/install.sh
```

For macOS with zsh, and Claude Code already installed. Not made by or affiliated with Anthropic.

This adds one line to `~/.zshrc` that puts `bin/` first on `PATH`. Open a new terminal, then log the Team profile in once:

```sh
claude-team login
```

In the browser, choose the organisation with the **Team** plan. The command shows the plan, organisation, id and email, refuses anything but a Team (or Enterprise) plan, and asks to pin that organisation. Your personal login is not touched.

## Switch

```sh
claude-team mark ~/path/to/customer   # plain `claude` uses Team in this folder and below
claude-team                           # Team, once, in any folder
claude                                # everywhere else: personal, as before
```

`mark` writes a small file, `.use-claude-team`, in the folder. It holds no secrets, so you can commit it or ignore it. Delete it to undo.

The file travels with a copy of the folder, so `cca` agents use Team too. **Mark the folder you start `cca` in**: `cca` copies only that folder, so a marker in a parent folder is left behind and the agent would run on the personal account.

### More than one Team organisation

Put `@name` first, with a short name you choose (lowercase letters, digits, `-`). Each name has its own login, pinned organisation and session history.

```sh
claude-team @acme login                  # once: log in to the other Team organisation
claude-team @acme mark ~/path/to/acme    # plain `claude` uses that one there
claude-team @acme                        # once, in an unmarked folder
```

Without `@name`, `login` and `mark` mean the first Team organisation (`default`). In a marked folder, `claude` and `claude-team` follow the marker, and asking for another team there is refused. The nearest marker wins when folders are nested.

## Check which organisation a session uses

```sh
claude-team status       # in a terminal
! claude-team status     # inside a Claude Code session
```

It shows the account of this session, and which one `claude` picks in this folder, and every Team profile. Look at the **plan and the org id**, not the name: a personal Max organisation can have the company's name too. `plan: team` and `check: OK` is what you want. A Team session also shows `TEAM <name>: <organisation> (team)` in its status line.

## How it works

- Claude Code keeps a separate login, in a separate macOS Keychain entry, for each `CLAUDE_CONFIG_DIR` ([docs](https://code.claude.com/docs/en/authentication#credential-management)). The Team profile is `~/.claude-team`; a named one is `~/.claude-team-<name>`.
- `bin/claude` looks for a `.use-claude-team` file in the folder or above it. Found: it starts the Team profile that the file names. Not found: it starts the real `claude` unchanged.
- Before each Team start it runs `claude auth status` and refuses to start unless the login is a claude.ai login, on a Team plan, in the pinned organisation. It never falls back to the personal account.
- It removes `ANTHROPIC_*`, `CLAUDE_CODE_OAUTH_*` and `CLAUDE_CODE_USE_*` variables, because those win over a login. It also refuses to start when a `.claude/settings.json` sets a key or another endpoint; `claude auth status` does not show that case.
- It turns off `/feedback`, the feedback survey and error reports in Team sessions. Feedback uploads the conversation and is kept for 5 years.

The scripts never read, print or store a token, open no port, and send nothing anywhere. `team-org-id` in each profile folder holds only the organisation id.

### Why not a proxy on 127.0.0.1

It would have to hold the Team login's token and forward it. Anthropic's terms say developers may not "collect, store, or intermediate Claude.ai credentials or session tokens" ([docs](https://code.claude.com/docs/en/legal-and-compliance#authentication-and-credential-use)). A separate profile needs no token handling and is the documented way to use two accounts.

## What it does not cover

- **VS Code extension, desktop app, claude.ai.** They don't start through this command. For customer work, use the terminal (the one in VS Code is fine).
- **A personal session that reads a marked folder** (`cd`, `--add-dir`, a path in a prompt). The choice is made when a session starts. Start customer work in the customer folder.
- **`/login` inside a Team session.** The status line turns into a warning, and the next start is refused; the running session is not stopped.
- **Scripts that call `~/.local/bin/claude` by its full path**, or that run without your `~/.zshrc` (cron, launchd).

The Team profile starts clean: your personal hooks, plugins, skills, MCP servers and `CLAUDE.md` are not in it. That is on purpose, since hooks, plugins and MCP servers can send customer data to other parties. To share only your instructions:

```sh
ln -s ~/.claude/CLAUDE.md ~/.claude-team/CLAUDE.md
```

Do the same for each `~/.claude-team-<name>`.

The tool chooses the account. Whether the Team organisation's terms and DPA cover a customer's data is for you to confirm. Team falls under Anthropic's Commercial Terms; Pro and Max fall under the Consumer Terms ([docs](https://code.claude.com/docs/en/legal-and-compliance#license)).

## Uninstall

Delete the line ending in `# claude-team-proxy` from `~/.zshrc`. To log the Team profile out, run `claude-team auth logout` first (`claude-team @name auth logout` for each other one).

## Test

`./test.sh` uses a fake `claude` and a temporary home folder.
