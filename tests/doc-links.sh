#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$root"

failed=0
checked=0
while IFS= read -r doc; do
  dir="$(dirname "$doc")"
  while IFS= read -r target; do
    path="${target%%#*}"
    anchor=""
    [[ "$target" == *"#"* ]] && anchor="${target#*#}"
    [ -z "$path" ] && continue
    file="$dir/$path"
    checked=$((checked + 1))
    if [ ! -e "$file" ]; then
      echo "FAIL $doc links to missing $target" >&2
      failed=1
    elif [[ "$anchor" =~ ^L([0-9]+)(-L([0-9]+))?$ ]]; then
      last="${BASH_REMATCH[3]:-${BASH_REMATCH[1]}}"
      if [ "$(wc -l <"$file")" -lt "$last" ]; then
        echo "FAIL $doc links to line $last of $path, which is shorter" >&2
        failed=1
      fi
    fi
  done < <(grep -oE '\]\([^)#:]+(#[^)]*)?\)' "$doc" | sed -E 's/^\]\((.*)\)$/\1/' | grep -vE '^(https?|mailto):')
done < <(git ls-files --cached --others --exclude-standard '*.md')

[ "$failed" = 0 ] && echo "ok   $checked relative links resolve"
exit "$failed"
