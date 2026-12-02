#!/bin/sh
# Install the refusal files into an existing repository.
#
#   ./install.sh /path/to/repo          copy the files
#   ./install.sh /path/to/repo --force  overwrite existing files
#
# The script copies three things and leaves everything else alone:
#   .claude/settings.json         deny all tools + register the hook
#   .claude/hooks/deny-claude-code.sh
#   CLAUDE.md                     the rule in prose
set -eu

usage() {
  echo "usage: $0 /path/to/repo [--force]" >&2
  exit 2
}

[ $# -ge 1 ] || usage
target=$1
shift
force=0
for arg in "$@"; do
  case $arg in
    --force) force=1 ;;
    *) usage ;;
  esac
done

src=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
[ -d "$target" ] || { echo "install: $target is not a directory" >&2; exit 1; }
target=$(CDPATH= cd -- "$target" && pwd)

mkdir -p "$target/.claude/hooks"

copy() { # copy <relative path>
  rel=$1
  dst=$target/$rel
  if [ -e "$dst" ] && [ "$force" != 1 ]; then
    echo "install: $rel exists, skipped (use --force to overwrite)"
    return
  fi
  cp "$src/$rel" "$dst"
  echo "install: $rel"
}

copy .claude/settings.json
copy .claude/hooks/deny-claude-code.sh
copy CLAUDE.md
chmod +x "$target/.claude/hooks/deny-claude-code.sh"

if [ ! -e "$target/AGENTS.md" ]; then
  copy AGENTS.md
else
  echo "install: AGENTS.md exists, left alone (edit it yourself if you want the clauses)"
fi

cat <<TXT

Done. Next steps:
  1. git add .claude CLAUDE.md AGENTS.md
  2. git commit -m "Refuse Claude Code"
  3. verify: ./verify.sh $target
TXT
