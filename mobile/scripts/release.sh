#!/usr/bin/env bash
# One command for a new version of the Brix CRM apps (Google Play + App Store).
#   bash mobile/scripts/release.sh 1.0.1            # bump to 1.0.1, next build number, build both, send both to review
#   bash mobile/scripts/release.sh 1.0.1 --no-submit  # build and upload only
# Steps:
#   1. mobile/version.json: versionName = $1, versionCode + 1 (Android versionCode = iOS build number); commit.
#   2. Android: signed AAB (upload key ~/.config/brix-app/upload.properties) -> /data/projects/brix-store-builds/.
#   3. iOS: mirror the shell to ctmakc/brix-crm-app, run the workflow with upload=true (signed IPA -> App Store Connect).
#   4. Google Play: AAB into the production track and «Send for review» through the owner's Chrome at night
#      (store/tools/play_release.py; there is no Play API key) — needs BH_OWNER_WHY, the Chrome queue may answer 75: rerun step 4 with --only-play.
#   5. App Store: new version, the uploaded build, «What's new», submit for review (store/tools/asc_release.py, ASC API key).
# The web app itself (brix.apps.mmix.biz) is deployed by deploy/deploy-preview.sh: most changes need no new app version.
set -euo pipefail
cd "$(dirname "$0")/.."
ROOT=$(git rev-parse --show-toplevel)
VER=${1:?usage: release.sh X.Y.Z [--no-submit|--only-play|--only-ios]}
MODE=${2:-}
OUT=/data/projects/brix-store-builds; mkdir -p "$OUT"
export PATH="$HOME/.nvm/versions/node/v22.22.3/bin:$PATH"

if [ "$MODE" != "--only-play" ] && [ "$MODE" != "--only-ios" ]; then
  CODE=$(python3 -c "import json;print(json.load(open('version.json'))['versionCode']+1)")
  printf '{ "versionName": "%s", "versionCode": %s }\n' "$VER" "$CODE" > version.json
  git -C "$ROOT" add mobile/version.json && git -C "$ROOT" commit -qm "Mobile apps: version $VER ($CODE)" || true
else
  CODE=$(python3 -c "import json;print(json.load(open('version.json'))['versionCode'])")
fi
AAB="$OUT/brix-$VER-vc$CODE.aab"
echo "== Brix CRM $VER ($CODE)"

if [ "$MODE" != "--only-play" ] && [ "$MODE" != "--only-ios" ]; then
  BRIX_VERSION_CODE=$CODE BRIX_VERSION_NAME=$VER bash scripts/android-build.sh bundle >/dev/null
  cp android/app/build/outputs/bundle/release/app-release.aab "$AAB"
  echo "android: $AAB"
fi

if [ "$MODE" != "--only-play" ]; then
  bash scripts/ios-mirror.sh
  gh workflow run ios-build.yml -R ctmakc/brix-crm-app -f upload=true -f build="$CODE" -f version="$VER"
  sleep 15
  RUN=$(gh run list -R ctmakc/brix-crm-app --workflow ios-build.yml --event workflow_dispatch --limit 1 --json databaseId -q '.[0].databaseId')
  echo "ios: run $RUN (https://github.com/ctmakc/brix-crm-app/actions/runs/$RUN)"
  gh run watch "$RUN" -R ctmakc/brix-crm-app --exit-status >/dev/null && echo "ios: uploaded to App Store Connect"
fi

[ "$MODE" = "--no-submit" ] && { echo "built and uploaded; not sent for review"; exit 0; }

if [ "$MODE" != "--only-play" ]; then
  python3 store/tools/asc_release.py --version "$VER" --build "$CODE" --submit
fi
if [ "$MODE" != "--only-ios" ]; then
  BRIX_STORE="$(pwd)/store" BRIX_AAB="$AAB" BRIX_VER="$VER" BRIX_CODE="$CODE" \
    BH_OWNER_WHY="${BH_OWNER_WHY:-Google Play Console (кабинет INNOVA): выпуск Brix CRM $VER — команда release.sh}" \
    browser-harness < store/tools/play_release.py
fi
