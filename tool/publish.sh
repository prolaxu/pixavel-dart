#!/bin/bash
# Publishes pixavel, and then the kit that needs it:
#
#   tool/publish.sh --dry-run
#   tool/publish.sh
set -e
root=$(cd "$(dirname "$0")/.." && pwd)
cd "$root"
[ -z "$(git status --porcelain)" ] || { echo "Commit first."; exit 1; }
dart pub publish "$@"

# .pubignore keeps the kit out of the package above, and would keep it out of its own as well.
copy=$(mktemp -d); trap 'rm -rf "$copy"' EXIT
git archive HEAD:kit | tar -x -C "$copy"
rm "$copy/pubspec_overrides.yaml"
if [ "$1" = --dry-run ]; then
  # The version it needs may not be out yet.
  printf 'dependency_overrides:\n  pixavel:\n    path: %s\n' "$root" > "$copy/pubspec_overrides.yaml"
else
  # In a new release it takes pub.dev a while to know the package above.
  for _ in $(seq 30); do
    (cd "$copy" && flutter pub get --no-example > /dev/null 2>&1) && break
    echo "Waiting for pub.dev"; sleep 20
  done
fi
cd "$copy" && dart pub publish "$@"
