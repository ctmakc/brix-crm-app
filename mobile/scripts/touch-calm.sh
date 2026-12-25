#!/usr/bin/env bash
# touch-calm.sh <seconds>: keeps GitHub's throwaway Mac usable while a simulator runs (CI only, never on a person's Mac).
# The xcode-27 image of 16.12.2026 never settles: load 400+ from Siri, indexing and crash reports
# (https://github.com/actions/runner-images/issues/15553). A paused process does not come back, a killed one does.
[ "$GITHUB_ACTIONS" = true ] || { echo "only for GitHub Actions"; exit 1; }
END=$(( $(date +%s) + ${1:-3000} ))
NOISE='/(siriactionsd|siriinferenced|siriknowledged|assistantd|SetStoreUpdateService|spindump|ReportCrash|ReportCrashService|mds_stores|mdworker_shared|mediaanalysisd|photoanalysisd|photolibraryd|intelligenceplatformd|knowledgeconstructiond|modelcatalogd|generativeexperiencesd|softwareupdated|triald|tipsd|searchd|suggestd|proactived|healthd|newsd|passd|itunesstored|appstored)( |$)'
sudo mdutil -a -i off >/dev/null 2>&1
i=0
while [ "$(date +%s)" -lt "$END" ]; do
  sudo pkill -STOP -f "$NOISE"
  [ $((i % 6)) = 0 ] && { echo "$(date +%T) $(sysctl -n vm.loadavg) $(sysctl -n vm.swapusage)"; ps -Aceo pcpu,state,comm -r | sed -n 2,9p | tr -s ' ' | tr '\n' ';'; echo; }
  i=$((i+1)); sleep 10
done
