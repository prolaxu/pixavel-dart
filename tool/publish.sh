#!/bin/bash
# Publishes pixavel, then the kit that needs it, then the addons:
#
#   tool/publish.sh --dry-run
#   tool/publish.sh
#
# A package whose version is on pub.dev already is left out.
set -e
root=$(cd "$(dirname "$0")/.." && pwd)
cd "$root"
[ -z "$(git status --porcelain)" ] || { echo "Commit first."; exit 1; }

is_out() { # folder
  local name version
  name=$(sed -n 's/^name: //p' "$1/pubspec.yaml"); version=$(sed -n 's/^version: //p' "$1/pubspec.yaml")
  curl -sf "https://pub.dev/api/packages/$name/versions/$version" > /dev/null
}

if is_out .; then echo "pixavel is out already"; else dart pub publish "$@"; fi

all=$(mktemp -d); trap 'rm -rf "$all"' EXIT
for package in kit addons/*; do
  if is_out "$package"; then echo "$package is out already"; continue; fi
  echo "== $package"
  # .pubignore keeps these out of the package above, and would keep them out of their own as well.
  copy=$all/$(basename "$package"); mkdir "$copy"
  git archive "HEAD:$package" | tar -x -C "$copy"
  rm "$copy/pubspec_overrides.yaml"
  if [ "$1" = --dry-run ]; then
    # The versions it needs may not be out yet.
    {
      printf 'dependency_overrides:\n  pixavel:\n    path: %s\n' "$root"
      [ "$package" = kit ] || printf '  pixavel_kit:\n    path: %s\n' "$root/kit"
    } > "$copy/pubspec_overrides.yaml"
  else
    # In a new release it takes pub.dev a while to know the packages above.
    for _ in $(seq 30); do
      (cd "$copy" && flutter pub get --no-example > /dev/null 2>&1) && break
      echo "Waiting for pub.dev"; sleep 20
    done
  fi
  (cd "$copy" && dart pub publish "$@")
done
