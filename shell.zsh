# Loaded from ~/.zshrc by install.sh.
export PATH="${${(%):-%x}:A:h}/bin:$PATH"

# `cc @name ...` is `claude @name ...`. Everything else stays the C compiler,
# which is what `cc` is on macOS.
cc() {
  if [[ "${1:-}" == @[a-z0-9]* && "$1" != *[./]* ]]; then claude "$@"; else command cc "$@"; fi
}
