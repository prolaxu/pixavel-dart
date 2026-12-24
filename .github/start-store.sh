#!/bin/bash
# Starts the example server of pixavel-php on port 8000, from the branch with this one's name
# if there is one.
set -e
url=https://github.com/prolaxu/pixavel-php; to=$RUNNER_TEMP/pixavel-php
git clone -q --depth 1 -b "${GITHUB_HEAD_REF:-$GITHUB_REF_NAME}" "$url" "$to" || git clone -q --depth 1 "$url" "$to"
composer install --no-dev --no-interaction --quiet --working-dir="$to"
nohup php -S 0.0.0.0:8000 "$to/examples/store/index.php" > "$RUNNER_TEMP/store.log" 2>&1 &
curl -sf --retry 10 --retry-connrefused --retry-delay 1 http://127.0.0.1:8000/api/pixavel/manifest > /dev/null
