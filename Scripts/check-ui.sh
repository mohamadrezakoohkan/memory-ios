#!/bin/bash
set -euo pipefail

case "${1:-}" in
  iPhone|iPad)
    scheme=MobileFlow
    udid=$(xcrun simctl list devices available -j | python3 -c '
import json, sys
devices = json.load(sys.stdin)["devices"]
for runtime in sorted((r for r in devices if ".iOS-" in r), reverse=True):
    matches = [d for d in devices[runtime] if d["name"].startswith(sys.argv[1])]
    if matches:
        print(matches[0]["udid"])
        break
else:
    sys.exit("Install a matching iOS Simulator runtime")
' "$1")
    destination="platform=iOS Simulator,id=$udid"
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
    CODE_SIGN_IDENTITY=- > "$out/test.log" 2>&1 || status=$?
if [[ -d "$bundle" ]]; then
    xcrun xcresulttool get test-results summary --path "$bundle" > "$out/summary.json"
    xcrun xcresulttool export attachments --path "$bundle" --output-path "$out/attachments"
fi
if [[ $status != 0 ]]; then
    grep -E 'error:|failed:|Testing failed' "$out/test.log" | cut -c 1-400 | tail -30 || true
    tail -110 "$out/test.log" | cut -c 1-400
    exit "$status"
fi
python3 - "$out/summary.json" <<'PY'
import json, sys
summary = json.load(open(sys.argv[1]))
if summary["passedTests"] < 1:
    sys.exit("No UI test passed")
print(summary["title"], summary["result"])
PY
