#!/bin/bash
# Tests with a fake `claude` and a temporary home: no network, no real login.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
T="$(cd "$(mktemp -d)" && pwd -P)"
export HOME="$T/home"; mkdir -p "$HOME/real bin" "$HOME/customer/sub" "$HOME/private" "$HOME/keys/.claude"
unset CLAUDE_CONFIG_DIR CLAUDECODE CLAUDE_CODE_SESSION_ID ANTHROPIC_API_KEY ANTHROPIC_BASE_URL
cat > "$HOME/real bin/claude" <<'FAKE'
#!/bin/bash
# Fake Claude Code: the login comes from a file per profile.
dir="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
case "${1:-} ${2:-}" in
  "auth status") cat "$dir/fake-login" 2>/dev/null || echo '{"loggedIn":false,"authMethod":"none","apiProvider":"firstParty","loginExpiresAt":null}' ;;
  "auth login") cp "$HOME/next-login" "$dir/fake-login" ;;
  *) echo "RAN dir=$(basename "$dir") key=${ANTHROPIC_API_KEY:-none} url=${ANTHROPIC_BASE_URL:-none} session=${CLAUDE_CODE_SESSION_ID:-none} args=$*" ;;
esac
FAKE
chmod +x "$HOME/real bin/claude"
export PATH="$HERE/bin:$HOME/real bin:/usr/bin:/bin"
login() { printf '{"loggedIn":true,"authMethod":"%s","apiProvider":"firstParty","orgName":"Acme B.V.","orgId":"%s","subscriptionType":"%s","email":"a@example.com","loginExpiresAt":null}' "$1" "$2" "$3"; }
mkdir -p "$HOME/.claude"; login claude.ai org-personal max > "$HOME/.claude/fake-login"
n=0; bad=0
t() { # name, expected exit code, expected text, command...
  local name="$1" code="$2" want="$3" out rc; shift 3
  out="$("$@" 2>&1 </dev/null)"; rc=$?; n=$((n+1))
  if [ "$rc" = "$code" ] && [[ "$out" == *"$want"* ]]; then echo "ok   $name"; else bad=$((bad+1)); echo "FAIL $name (exit $rc)"; echo "$out" | sed 's/^/     /'; fi
}
in_dir() { ( cd "$1" && shift && "$@" ); }
yes_login() { echo y | claude-team login; }

t "unmarked folder: personal, untouched" 0 "RAN dir=.claude key=k url=none session=none args=-p a b" in_dir "$HOME/private" env ANTHROPIC_API_KEY=k claude -p "a b"
t "mark a folder" 0 "Marked" claude-team mark "$HOME/customer"
t "home folder cannot be marked" 1 "not marking" claude-team mark "$HOME"
t "marked, not logged in: refuses" 1 "not logged in" in_dir "$HOME/customer" claude hi
login claude.ai org-personal max > "$HOME/next-login"
t "login on a Max org with the company's name: refused" 1 "plan 'max'" yes_login
t "and it does not start" 1 "refusing to start" in_dir "$HOME/customer" claude hi
login claude.ai org-team team > "$HOME/next-login"
t "login without saying yes: not pinned" 1 "not pinned" claude-team login
t "unpinned: refuses" 1 "no organisation pinned" in_dir "$HOME/customer" claude hi
t "login on the Team org: pinned" 0 "Done." yes_login
t "seeded settings are valid JSON" 0 "org-team" plutil -extract forceLoginOrgUUID raw "$HOME/.claude-team/settings.json"
t "marked folder: Team" 0 "RAN dir=.claude-team" in_dir "$HOME/customer" claude hi
t "subfolder: Team" 0 "RAN dir=.claude-team" in_dir "$HOME/customer/sub" claude hi
ln -s "$HOME/customer/sub" "$HOME/private/link"
t "symlink into a marked folder: Team" 0 "RAN dir=.claude-team" in_dir "$HOME/private/link" claude hi
cp -R "$HOME/customer" "$HOME/copy"
t "copy of a marked folder: Team" 0 "RAN dir=.claude-team" in_dir "$HOME/copy" claude hi
t "claude-team in any folder: Team" 0 "RAN dir=.claude-team" in_dir "$HOME/private" claude-team hi
t "env keys and endpoint dropped" 0 "key=none url=none" in_dir "$HOME/customer" env ANTHROPIC_API_KEY=k ANTHROPIC_BASE_URL=http://x claude hi
t "detached from a personal session" 0 "session=none" in_dir "$HOME/customer" env CLAUDECODE=1 CLAUDE_CODE_SESSION_ID=s claude hi
t "child of a Team session stays Team" 0 "RAN dir=.claude-team" in_dir "$HOME/private" env CLAUDE_CONFIG_DIR="$HOME/.claude-team" claude hi
echo '{"env":{"ANTHROPIC_API_KEY":"SECRETVALUE"}}' > "$HOME/keys/.claude/settings.json"
t "API key in project settings: refused" 1 "sets ANTHROPIC_API_KEY" in_dir "$HOME/keys" claude-team hi
out="$(in_dir "$HOME/keys" claude-team hi 2>&1)"; n=$((n+1)); case "$out" in *SECRETVALUE*) bad=$((bad+1)); echo "FAIL key value printed" ;; *) echo "ok   key value not printed" ;; esac
t "status: Team profile OK" 0 "OK, the pinned Team" in_dir "$HOME/customer" claude-team status
t "status: personal session in a marked folder says so" 0 "session: PERSONAL" in_dir "$HOME/customer" claude-team status
login claude.ai org-other team > "$HOME/.claude-team/fake-login"
t "another Team org: refuses" 1 "another Team organisation" in_dir "$HOME/customer" claude hi
t "statusline warns" 0 "NOT THE TEAM ORG" env CLAUDE_CONFIG_DIR="$HOME/.claude-team" claude-team statusline
login api_key_helper "" "" > "$HOME/.claude-team/fake-login"
t "apiKeyHelper: refuses" 1 "api_key_helper" in_dir "$HOME/customer" claude hi
t "version needs no check" 0 "args=--version" in_dir "$HOME/customer" claude --version
t "personal login untouched" 0 "org-personal" cat "$HOME/.claude/fake-login"
login claude.ai org-team team > "$HOME/.claude-team/fake-login"
A="$HOME/acme"; mkdir -p "$A/sub" "$HOME/customer/acme-inside"
acme_login() { echo y | claude-team @acme login; }
t "second team: mark before login" 0 "Run: claude-team @acme login" claude-team @acme mark "$A"
t "second team: refuses before login, no fallback" 1 "Run: claude-team @acme login" in_dir "$A" claude hi
t "second team: same organisation as the first is refused" 1 "already uses this organisation" acme_login
login claude.ai org-acme team > "$HOME/next-login"
t "second team: login" 0 "Done." acme_login
t "second team: its folder" 0 "RAN dir=.claude-team-acme" in_dir "$A/sub" claude hi
t "plain claude-team follows the marker" 0 "RAN dir=.claude-team-acme" in_dir "$A" claude-team hi
t "first team still has its own folder" 0 "RAN dir=.claude-team key" in_dir "$HOME/customer" claude hi
t "asking for another team than the folder's: refused" 1 "marked for profile 'default', not 'acme'" in_dir "$HOME/customer" claude-team @acme hi
t "@name in any other folder" 0 "RAN dir=.claude-team-acme" in_dir "$HOME/private" claude-team @acme hi
t "from a session of team 1 into team 2's folder" 0 "RAN dir=.claude-team-acme key=none url=none session=none" in_dir "$A" env CLAUDE_CONFIG_DIR="$HOME/.claude-team" CLAUDECODE=1 CLAUDE_CODE_SESSION_ID=s claude hi
claude-team @acme mark "$HOME/customer/acme-inside" >/dev/null
t "nearest marker wins" 0 "RAN dir=.claude-team-acme" in_dir "$HOME/customer/acme-inside" claude hi
ln -s "$A" "$HOME/customer/acme-link"; ln -s "$A/sub" "$HOME/customer/acme-sub-link"
t "symlink to another team's marked folder: that team" 0 "RAN dir=.claude-team-acme" in_dir "$HOME/customer/acme-link" claude hi
t "symlink between two teams: refused" 1 "disagree" in_dir "$HOME/customer/acme-sub-link" claude hi
t "re-marking for another team: refused" 1 "already marked for profile 'acme'" claude-team mark "$A"
t "unknown name: refused" 1 "Run: claude-team @nope login" in_dir "$HOME/private" claude-team @nope hi
t "bad name: refused" 1 "not a profile name" claude-team @Bad_Name login
mkdir "$HOME/evil"; echo 'profile: ../x' > "$HOME/evil/.use-claude-team"
t "bad name in a marker: refused" 1 "invalid profile" in_dir "$HOME/evil" claude hi
t "status lists the other team" 0 "Team profile 'acme'" in_dir "$HOME/private" claude-team status
t "statusline names the team" 0 "TEAM acme" env CLAUDE_CONFIG_DIR="$HOME/.claude-team-acme" claude-team statusline
t "unmarked folder is still personal" 0 "RAN dir=.claude key" in_dir "$HOME/private" claude hi
t "install" 0 "Added" "$HERE/install.sh"
t "install again" 0 "Already installed" "$HERE/install.sh"
t "installed line wins in a login zsh" 0 "$HERE/bin/claude" /bin/zsh -lic 'whence -p claude'
echo "$((n-bad))/$n passed. Temporary files: $T"; [ "$bad" = 0 ]
