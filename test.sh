#!/bin/bash
# Tests with a fake `claude` and a temporary home: no network, no real login.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
T="$(cd "$(mktemp -d)" && pwd -P)"
export HOME="$T/home"; mkdir -p "$HOME/real bin" "$HOME/work" "$HOME/keys/.claude" "$HOME/.claude"
unset CLAUDE_CONFIG_DIR CLAUDECODE CLAUDE_CODE_SESSION_ID ANTHROPIC_API_KEY ANTHROPIC_BASE_URL
cat > "$HOME/real bin/claude" <<'FAKE'
#!/bin/bash
# Fake Claude Code: the login comes from a file per profile.
dir="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
case "${1:-} ${2:-}" in
  "auth status") cat "$dir/fake-login" 2>/dev/null || echo '{"loggedIn":false,"authMethod":"none","apiProvider":"firstParty","loginExpiresAt":null}' ;;
  "auth login") echo "BROWSER dir=$(basename "$dir")"; cp "$HOME/next-login" "$dir/fake-login" ;;
  *) printf 'RAN dir=%s key=%s url=%s session=%s args=' "$(basename "$dir")" "${ANTHROPIC_API_KEY:-none}" "${ANTHROPIC_BASE_URL:-none}" "${CLAUDE_CODE_SESSION_ID:-none}"; printf '[%s]' "$@"; echo ;;
esac
FAKE
chmod +x "$HOME/real bin/claude"
export PATH="$HERE/bin:$HOME/real bin:/usr/bin:/bin"
login() { printf '{"loggedIn":true,"authMethod":"%s","apiProvider":"firstParty","orgName":"Acme B.V.","orgId":"%s","subscriptionType":"%s","email":"a@example.com","loginExpiresAt":null}' "$1" "$2" "$3"; }
next() { login claude.ai "$1" "$2" > "$HOME/next-login"; }
login claude.ai org-personal max > "$HOME/.claude/fake-login"
n=0; bad=0
t() { # name, expected exit code, expected text, command...
  local name="$1" code="$2" want="$3" out rc; shift 3
  out="$("$@" 2>&1)"; rc=$?; n=$((n+1))
  if [ "$rc" = "$code" ] && [[ "$out" == *"$want"* ]]; then echo "ok   $name"; else bad=$((bad+1)); echo "FAIL $name (exit $rc)"; echo "$out" | sed 's/^/     /'; fi
}
typed() { local in="$1"; shift; printf "$in" | "$@"; }
in_dir() { ( cd "$1" && shift && "$@" ); }
cd "$HOME/work"

t "plain claude: personal, untouched" 0 "RAN dir=.claude key=k url=none session=none args=[-p][a b][]" env ANTHROPIC_API_KEY=k claude -p "a b" ""
t "no arguments" 0 "RAN dir=.claude " claude
t "unknown name: refused, not personal" 1 "no login called 'hyre'" claude @hyre hi
next org-team team
t "login: no name, nothing changed" 1 "nothing changed" typed '\n' claude login
t "login: bad name" 1 "can't be a name" typed 'Bad Name\n' claude login
t "login: not confirmed, not saved" 1 "not saved" typed 'hyre\nn\n' claude login
t "and it does not start" 1 "no login called 'hyre'" claude @hyre hi
t "login: asks the name, keeps a finished login" 0 "Saved. Start a session with: claude @hyre" typed 'hyre\ny\n' claude login
t "seeded settings are valid JSON" 0 "org-team" plutil -extract forceLoginOrgUUID raw "$HOME/.claude-hyre/settings.json"
t "@name" 0 "RAN dir=.claude-hyre key=none url=none session=none args=[hi]" claude @hyre hi
t "@name with flags" 0 "args=[--dangerously-skip-permissions][--model][opus]" claude @hyre --dangerously-skip-permissions --model opus
t "@name after an alias's flags" 0 "RAN dir=.claude-hyre key=none url=none session=none args=[--dangerously-skip-permissions][hi]" claude --dangerously-skip-permissions @hyre hi
t "@name inside a prompt is just text" 0 "RAN dir=.claude key=none url=none session=none args=[ask @hyre about it]" claude "ask @hyre about it"
t "a file mention is not a name" 0 "args=[@README.md]" claude @README.md
t "after -- nothing is a name" 0 "RAN dir=.claude key=none url=none session=none args=[mcp][--][@hyre]" claude mcp -- @hyre
t "mistyped name: refused" 1 "no login called 'hyer'" claude @hyer hi
t "env keys and endpoint dropped" 0 "key=none url=none" env ANTHROPIC_API_KEY=k ANTHROPIC_BASE_URL=http://x claude @hyre hi
t "detached from a personal session" 0 "session=none" env CLAUDECODE=1 CLAUDE_CODE_SESSION_ID=s claude @hyre hi
next org-acme team
t "second login, name as argument" 0 "Saved." typed 'y\n' claude login acme
t "second login is separate" 0 "RAN dir=.claude-acme" claude @acme hi
t "first login still there" 0 "RAN dir=.claude-hyre" claude @hyre hi
next org-team team
t "same organisation twice: says so" 1 "@hyre is on this same organisation" typed 'n\n' claude login third
next org-personal2 max
t "personal plan under a name: warns" 0 "Not for customer data" typed 'y\n' claude @side login
t "login through the alias flag" 1 "nothing changed" typed '\n' claude --dangerously-skip-permissions login
t "login personal uses the normal profile" 0 "BROWSER dir=.claude" typed '' claude login personal
H="CLAUDE_CONFIG_DIR=$HOME/.claude-hyre"
t "claude inside a @hyre session stays there" 0 "RAN dir=.claude-hyre" env "$H" CLAUDECODE=1 CLAUDE_CODE_SESSION_ID=s claude hi
t "@personal inside a @hyre session" 0 "RAN dir=.claude key=none url=none session=none" env "$H" CLAUDECODE=1 CLAUDE_CODE_SESSION_ID=s claude @personal hi
t "your own CLAUDE_CONFIG_DIR is left alone" 0 "RAN dir=other" env CLAUDE_CONFIG_DIR="$HOME/other" claude hi
echo '{"env":{"ANTHROPIC_API_KEY":"SECRETVALUE"}}' > "$HOME/keys/.claude/settings.json"
t "API key in project settings: refused" 1 "sets ANTHROPIC_API_KEY" in_dir "$HOME/keys" claude @hyre hi
out="$(in_dir "$HOME/keys" claude @hyre hi 2>&1)"; n=$((n+1)); case "$out" in *SECRETVALUE*) bad=$((bad+1)); echo "FAIL key value printed" ;; *) echo "ok   key value not printed" ;; esac
t "logins: personal session" 0 "This session: personal" claude logins
t "logins: named session" 0 "This session: @hyre" env "$H" claude logins
t "logins: lists the others" 0 "@acme (claude @acme)" claude logins
echo acme-dpa > "$HOME/.claude-acme/login-name"; echo mine > "$HOME/.claude/login-name"
t "login-name: starts that login" 0 "claude: @acme-dpa, Acme B.V., plan team" claude @acme-dpa hi
t "login-name: in the login's own folder" 0 "RAN dir=.claude-acme" claude @acme-dpa hi
t "login-name: its own name still works" 0 "RAN dir=.claude-acme" claude @acme hi
t "login-name of the normal login" 0 "RAN dir=.claude key" env "$H" CLAUDECODE=1 claude @mine hi
t "logins: by login-name" 0 "@acme-dpa (claude @acme-dpa)" claude logins
t "login by login-name: the same folder, no new one" 0 "Saved. Start a session with: claude @acme-dpa" typed 'y\n' claude login acme-dpa
t "and no folder of that name" 1 "" test -e "$HOME/.claude-acme-dpa"
echo acme-dpa > "$HOME/.claude-side/login-name"
t "two logins with one name: refused" 1 "two logins go by the name 'acme-dpa'" claude @acme-dpa hi
t "and no login under it" 1 "two logins go by" typed 'y\n' claude login acme-dpa
echo '../x y' > "$HOME/.claude-side/login-name"
t "a bad login-name counts as none" 0 "@side (claude @side)" claude logins
rm "$HOME/.claude-acme/login-name" "$HOME/.claude/login-name" "$HOME/.claude-side/login-name"
t "statusline names the login" 0 "@hyre: Acme B.V. (team)" typed '{}' env "$H" claude __statusline
login claude.ai org-team max > "$HOME/.claude-hyre/fake-login"
t "Team login now on a personal plan: refused" 1 "now on 'max'" claude @hyre hi
login claude.ai org-other team > "$HOME/.claude-hyre/fake-login"
t "other organisation than at login: refused" 1 "another organisation" claude @hyre hi
t "statusline warns" 0 "WRONG ACCOUNT" typed '{}' env "$H" claude __statusline
login api_key_helper "" "" > "$HOME/.claude-hyre/fake-login"
t "apiKeyHelper: refused" 1 "api_key_helper" claude @hyre hi
t "version needs no check" 0 "args=[--version]" claude @hyre --version
printf 'alias c=x\nexport PATH=/old/bin:"$PATH" # claude-team-proxy\n' > "$HOME/.zshrc"
t "install" 0 "Added" "$HERE/install.sh"
t "install again" 0 "Already installed" "$HERE/install.sh"
t "old line replaced, the rest kept" 0 "1 1" echo "$(grep -c claude-team-proxy "$HOME/.zshrc") $(grep -c 'alias c=x' "$HOME/.zshrc")"
t "installed claude wins in a login zsh" 0 "$HERE/bin/claude" /bin/zsh -lic 'whence -p claude'
t "cc @name is claude" 0 "RAN dir=.claude-acme" /bin/zsh -lic "export PATH=\"\$PATH:\$HOME/real bin\"; path=(${HERE}/bin \"\$HOME/real bin\" \$path); cc @acme hi"
t "cc is still the C compiler" 0 "clang" /bin/zsh -lic 'cc --version'
echo "$((n-bad))/$n passed. Temporary files: $T"; [ "$bad" = 0 ]
