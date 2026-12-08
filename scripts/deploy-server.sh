#!/bin/zsh
set -euo pipefail

repo=${0:A:h:h}
host=kutluhan@macmini-server
dir=/srv/data/apps/gitvitals
site=https://gitvitals.kutluhangil.dev
[[ -f $repo/deploy/tunnel.env ]] || { echo "deploy/tunnel.env missing" >&2; exit 1; }
[[ -f $repo/deploy/.env ]] || { echo "deploy/.env missing" >&2; exit 1; }

ssh $host "mkdir -p $dir/src $dir/app"
rsync -az --delete \
  --exclude node_modules --exclude dist --exclude .git \
  --exclude '.env*' --exclude deploy/tunnel.env --exclude deploy/.env \
  "$repo/" "$host:$dir/src/"

ssh $host "docker run --rm --user 1000:1000 -e HOME=/tmp -v $dir:/work -w /work/src node:22-alpine sh -c '
  npm install --no-audit --no-fund &&
  npm run build &&
  npm prune --omit=dev &&
  rm -rf /work/app/* &&
  cp -a dist node_modules package.json /work/app/
'"

docker --context macmini compose -f "$repo/deploy/compose.yaml" up -d --force-recreate

for i in {1..20}; do
  if curl -fsS --max-time 5 "$site/" >/dev/null 2>&1; then
    echo "live: $site"
    exit 0
  fi
  sleep 3
done
echo "health check failed" >&2
exit 1
