#!/usr/bin/env sh
set -eu
violations=$(grep -rl 'package:http' lib/ | while IFS= read -r file; do
  case "$file" in
    lib/core/api/*|lib/features/*/*_repository.dart) ;;
    *) printf '%s\n' "$file" ;;
  esac
done)
if [ -n "$violations" ]; then
  printf 'Forbidden package:http imports:\n%s\n' "$violations" >&2
  exit 1
fi
