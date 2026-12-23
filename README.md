# claude-team-proxy

Several Claude Code logins next to each other: your personal plan as the default, and a Claude Team organisation when you ask for it.

```sh
claude login          # asks for a name, then logs you in under it
claude @hyre          # a session on that login
claude                # your personal login, as before
```

Despite the name there is no network proxy. It is a small bash script that picks which Claude Code profile starts, and checks its login first.

## Install

```sh
git clone https://github.com/janwilmake/claude-team-proxy ~/claude-team-proxy && ~/claude-team-proxy/install.sh
```

For macOS with zsh, and Claude Code already installed. It adds one line to `~/.zshrc`; open a new terminal after it. Not made by or affiliated with Anthropic.

## Use

| You type | What happens |
| --- | --- |
| `claude login` | Asks for a name, opens the browser, shows the account, saves it under that name |
| `claude login hyre` | The same, without the question. Also to log in again |
| `claude login personal` | Logs in to your normal, personal profile |
| `claude @hyre` | Starts a session on that login |
| `claude @hyre --resume`, `-p "..."`, `--dangerously-skip-permissions` | Claude Code's own arguments work as always |
| `cc @hyre` | The same as `claude @hyre`. Without `@name`, `cc` stays the C compiler |
| `claude logins` | Every login, and the one this session uses |
| `claude @hyre auth logout` | Logs that one out |

`@name` also works after other flags, so it works with an alias such as `alias c='claude --dangerously-skip-permissions'`: `c @hyre`. A name that doesn't exist is refused; it never falls back to another account.

Inside a session on `@hyre`, a `claude` started by that session stays on `@hyre`. Use `claude @personal` to leave it.

## Check which account a session uses

```sh
! claude logins     # inside a Claude Code session
```

Look at the **plan and the org id**, not the name: a personal Max organisation can have the company's name too. A named session also shows `@hyre: <organisation> (team)` in its status line.

## How it works

- Claude Code keeps a separate login, in a separate macOS Keychain entry, for each `CLAUDE_CONFIG_DIR` ([docs](https://code.claude.com/docs/en/authentication#credential-management)). `@hyre` is `~/.claude-hyre`.
- A login can go by another name: the first line of `login-name` in its folder, which `roost accounts label` writes. `@hyre` keeps working next to it, and the folder and the login stay. A name that two logins share is refused.
- Before each `@name` start it runs `claude auth status` and refuses unless it is the organisation you saved. A login saved on a Team or Enterprise plan must still be on one.
- It removes `ANTHROPIC_*`, `CLAUDE_CODE_OAUTH_*` and `CLAUDE_CODE_USE_*` variables, because those win over a login. It also refuses to start when a `.claude/settings.json` sets a key or another endpoint; `claude auth status` does not show that case.
- It turns off `/feedback`, the feedback survey and error reports in `@name` sessions. Feedback uploads the conversation and is kept for 5 years.

It never reads, prints or stores a token, opens no port, and sends nothing anywhere. `login-pin` in each profile holds only the organisation id and the plan.

### Why not a proxy on 127.0.0.1

It would have to hold the login's token and forward it. Anthropic's terms say developers may not "collect, store, or intermediate Claude.ai credentials or session tokens" ([docs](https://code.claude.com/docs/en/legal-and-compliance#authentication-and-credential-use)). A separate profile needs no token handling and is the documented way to use two accounts.

## What it does not do

- **It does not choose for you.** Forget `@name` and the session is personal. For customer data that needs a DPA, add a guard of your own to the personal profile.
- **It does not move a running session.** Start a new one. `/login` inside a session replaces that profile's login.
- **VS Code extension, desktop app, claude.ai** don't start through this command. The terminal in VS Code does.
- **Programs that start a new login shell** (such as `cca`) don't inherit the login. Pass the name along: `cca "prompt" @hyre`.

Each login starts clean: your personal hooks, plugins, skills, MCP servers and `CLAUDE.md` are not in it, since hooks, plugins and MCP servers can send data to other parties. To share only your instructions:

```sh
ln -s ~/.claude/CLAUDE.md ~/.claude-hyre/CLAUDE.md
```

The tool chooses the account. Whether its terms and DPA cover a customer's data is for you to confirm. Team falls under Anthropic's Commercial Terms; Pro and Max fall under the Consumer Terms ([docs](https://code.claude.com/docs/en/legal-and-compliance#license)).

## Uninstall

Log each name out with `claude @name auth logout`, then delete the line ending in `# claude-team-proxy` from `~/.zshrc`.

## Test

`./test.sh` uses a fake `claude` and a temporary home folder.
