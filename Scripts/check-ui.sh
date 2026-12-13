#!/bin/bash
set -euo pipefail

case "${1:-}" in
  iPhone|iPad)
    scheme=MobileFlow
    udid=$(xcrun simctl list devices available -j | python3 -c '
import json, sys
devices = json.load(sys.stdin)["devices"]
sdk = ".iOS-" + sys.argv[2].replace(".", "-")
for runtime in sorted((r for r in devices if ".iOS-" in r),
                      key=lambda r: (r.endswith(sdk), r), reverse=True):
    matches = [d for d in devices[runtime] if d["name"].startswith(sys.argv[1])]
    if matches:
        choice = next((d for d in matches if d["name"] in ("iPhone 16 Pro", "iPad Pro 11-inch (M4)")), matches[0])
        print(choice["name"], runtime, file=sys.stderr)
        print(choice["udid"])
        break
else:
    sys.exit("Install a matching iOS Simulator runtime")
' "$1" "$(xcrun --sdk iphonesimulator --show-sdk-version)")
    destination="platform=iOS Simulator,id=$udid"
    if [[ "${GITHUB_ACTIONS:-}" == true ]]; then
        xcrun simctl boot "$udid"
    fi
    ;;
  Mac) scheme=MacFlow; destination="platform=macOS" ;;
  *) echo "Use iPhone, iPad or Mac" >&2; exit 2 ;;
esac
mkdir -p .artifacts
out=$(mktemp -d "$PWD/.artifacts/$1.XXXXXX")
echo "UI evidence: $out"
bundle="$out/Test.xcresult"
status=0
xcodebuild test -workspace Memory.xcworkspace -scheme "$scheme" \
    -destination "$destination" -configuration Debug -parallel-testing-enabled NO \
    -resultBundlePath "$bundle" \
    CODE_SIGN_IDENTITY=- 2>&1 | tee "$out/test.log" | \
    awk '/Test Case|error:|failed:|Testing started|Testing failed|Test Suite|t = .*(Tap|Click|Launch|Type|Assert|Press|Terminate)/ { print; fflush() }' || status=$?
if [[ -d "$bundle" ]]; then
    xcrun xcresulttool get test-results summary --path "$bundle" > "$out/summary.json"
    xcrun xcresulttool export attachments --path "$bundle" --output-path "$out/attachments"
fi
if [[ $status != 0 ]]; then
    grep -E 'error:|failed:|Testing failed' "$out/test.log" | cut -c 1-400 | tail -30 || true
    tail -110 "$out/test.log" | cut -c 1-400
    exit "$status"
fi
python3 - "$out" "$1" <<'PY'
import json, sys
from pathlib import Path

root, destination = Path(sys.argv[1]), sys.argv[2]
summary = json.loads((root / "summary.json").read_text())
if summary["passedTests"] < 1:
    sys.exit("No UI test passed")
device = summary["devicesAndConfigurations"][0]["device"]
if destination != "Mac" and not device["deviceName"].startswith(destination):
    sys.exit("Wrong simulator family")
if destination == "Mac" and device["platform"] != "macOS":
    sys.exit("Expected native macOS")
evidence = root / "attachments"
groups = json.loads((evidence / "manifest.json").read_text())
names = [a["suggestedHumanReadableName"] for group in groups for a in group["attachments"]
         if (evidence / a["exportedFileName"]).stat().st_size]
stages = ["01-empty", "02-connected", "04-reflection", "04-search", "05-retained", "06-unlinked", "08-delete", "09-survivor", "10-export", "11-import", "12-duplicate", "13-timeline", "14-day", "15-media", "16-inbox", "17-sync", "18-meaning", "19-pair", "20-ask", "21-pattern", "22-imagine", "23-dated-recall", "24-decision", "25-library", "26-compose", "27-explore", "28-draft"]
if destination == "Mac":
    stages.append("07-second-window")
if destination == "iPad":
    stages.append("03-portrait")
for stage in stages:
    for label in (stage, stage + "-hierarchy"):
        if not any(n.split("_")[0].split(".")[0] == label for n in names):
            sys.exit(f"Missing evidence for {label}")
print(device["deviceName"], device["osVersion"], summary["result"], len(stages), "screens captured")
PY
