#!/usr/bin/env bash
# The iOS build runs on GitHub's macOS runners. The Brix repo is local (no GitHub remote), so the app shell
# (mobile/ without store/, plus the workflow; no server or web code, no secrets) is mirrored to the public repo
# ctmakc/brix-crm-app, where macOS minutes are free. Run from the Brix checkout:
#   bash mobile/scripts/ios-mirror.sh     -> push; the push builds a signed IPA + simulator screenshots (artifacts)
#   gh workflow run ios-build.yml -R ctmakc/brix-crm-app -f upload=true -f build=N -f version=X.Y.Z
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
MIRROR=${MIRROR:-ctmakc/brix-crm-app}
BRANCH=${BRANCH:-main}
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
git archive HEAD mobile .github/workflows/ios-build.yml .github/workflows/ios-touch.yml | tar -x -C "$TMP"
rm -rf "$TMP/mobile/store" "$TMP/mobile/android"
SRC=$(git rev-parse --short HEAD)
cd "$TMP"
git init -q -b "$BRANCH"
git remote add origin "https://github.com/$MIRROR.git"
if git fetch -q --depth 1 origin "$BRANCH" 2>/dev/null; then git reset -q --soft FETCH_HEAD; fi
git add -A
git -c user.name="$(git -C "$OLDPWD" config user.name)" -c user.email="$(git -C "$OLDPWD" config user.email)" \
  commit -q -m "Brix CRM app shell from brix@$SRC" || { echo "nothing to mirror"; exit 0; }
git push -q origin "HEAD:$BRANCH"
echo "mirrored brix@$SRC -> $MIRROR:$BRANCH"
