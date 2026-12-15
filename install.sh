#!/bin/bash
# Puts bin/ first on PATH through one line in ~/.zshrc. Safe to run again.
set -eu
BIN="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)/bin"
RC="$HOME/.zshrc"
chmod +x "$BIN/claude" "$BIN/claude-team"
LINE="export PATH=$(printf '%q' "$BIN"):\"\$PATH\" # claude-team-proxy"
if grep -qF "$LINE" "$RC" 2>/dev/null; then
  echo "Already installed in $RC."
else
  printf '\n%s\n' "$LINE" >> "$RC"
  echo "Added to $RC: $LINE"
fi
echo "Open a new terminal, then run: claude-team login"
