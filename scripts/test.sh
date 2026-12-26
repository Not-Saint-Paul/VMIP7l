#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."

case "$#:${1:-}" in
  0:) exec sh ./mvnw -B -ntp verify ;;
  1:--unit-only) exec sh ./mvnw -B -ntp test ;;
  *) printf 'Использование: %s [--unit-only]\n' "$0" >&2; exit 2 ;;
esac
