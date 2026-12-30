#!/bin/sh
# Copies the source to a Docker host over SSH, then builds and starts it there.
# Usage: scripts/deploy.sh user@host /absolute/remote/directory [port]
# The remote directory must be used for this project only: other files in it are deleted.
set -eu

[ $# -ge 2 ] || { sed -n '2,4p' "$0"; exit 1; }
host=$1
dir=$2
port=${3:-3000}

cd "$(dirname "$0")/.."
ssh "$host" "mkdir -p '$dir'"
rsync -az --delete \
  --exclude node_modules --exclude dist --exclude coverage --exclude .git \
  --exclude .env --exclude '*.sqlite*' --exclude .DS_Store \
  ./ "$host:$dir/"
ssh "$host" "cd '$dir' && SKIRMISH_PORT=$port docker compose up --detach --build --wait"
