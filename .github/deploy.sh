#!/bin/bash
# Installed by the admin as /usr/local/sbin/deploy-okna on the VPS.
set -euo pipefail
cd /opt/okna
exec 9>.deploy.lock
flock -n 9
stage=$(mktemp -d /opt/okna/release.XXXXXXXX)
trap 'rm -rf -- "$stage"' EXIT
chown okna-deploy "$stage"
runuser -u okna-deploy -- tar -xzf - --no-same-owner -C "$stage"
if [[ -n $(find "$stage" ! -type d ! -type f -print -quit) ]]; then
  echo 'Unexpected file type' >&2
  exit 1
fi
test -s "$stage/server.js"
test -s "$stage/.next/BUILD_ID"
test -d "$stage/.next/static"
test -d "$stage/public"
chown -R root:root "$stage"
chmod -R u=rwX,go=rX "$stage"
install -d -o okna -g okna "$stage/.next/cache"

rm -rf previous
mv site previous
if mv "$stage" site && systemctl restart okna &&
   curl -fsS --retry 8 --retry-delay 1 --retry-connrefused --max-time 4 http://127.0.0.1:3002/ >/dev/null; then
  cat site/.next/BUILD_ID
  exit 0
fi
echo 'Deployment failed, restoring previous release' >&2
rm -rf site
mv previous site
systemctl restart okna
exit 1
