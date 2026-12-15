#!/bin/bash
# Loads shell.zsh from ~/.zshrc, as the last line. Safe to run again.
set -eu
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
RC="$HOME/.zshrc"
chmod +x "$HERE/bin/claude"
LINE="source $(printf '%q' "$HERE/shell.zsh") # claude-team-proxy"
if grep -qxF "$LINE" "$RC" 2>/dev/null; then
  echo "Already installed in $RC."
else
  # Replace the line of an earlier version, if there is one.
  OLD=""; [ -f "$RC" ] && OLD="$(grep -v '# claude-team-proxy$' "$RC" || true)"
  printf '%s\n\n%s\n' "$OLD" "$LINE" > "$RC"
  echo "Added to $RC: $LINE"
fi
echo "Open a new terminal, then run: claude login"
