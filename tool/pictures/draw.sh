#!/bin/bash
# Draws the pictures of the documentation, which is in pixavel-php next to this repository:
#
#   tool/pictures/draw.sh
set -e
docs=$(cd "$(dirname "$0")/../../../pixavel-php/docs" && pwd)
cd "$(dirname "$0")"
php "$docs/build.php"
mkdir -p "$docs/pictures"
EXAMPLES="$docs/site/examples.json" OUT="$docs/pictures" flutter test test/draw_test.dart
php "$docs/build.php"
