#!/bin/sh
# Tries the folder prompts from a clean slate, as a new user. The test app has its own identity
# (com.kunal.circularity.trial), so its settings, history and folder access are separate from yours.
#
#   scripts/folder-prompt-test.sh build     builds the test app
#   scripts/folder-prompt-test.sh start [Desktop Downloads Documents]
#                                           quits every Circularity, resets the test app, puts three photos in a
#                                           "Circularity drop test" folder in each place named, opens the test app
#   scripts/folder-prompt-test.sh results   each wheel, question, answer, job and prompt since then
#   scripts/folder-prompt-test.sh finish    closes the test app, moves the test folders to the Trash, opens your own app
set -eu
cd "$(dirname "$0")/.."
ID=com.kunal.circularity.trial
APP="$PWD/build/Trial/Build/Products/Debug/Circularity.app"
NAME="Circularity drop test"
STAMP="${TMPDIR:-/tmp}/circularity-drop-test.start"
PHOTOS="/System/Library/Desktop Pictures" # they come with macOS

case "${1:-}" in
build)
    xcodebuild -project Circularity.xcodeproj -scheme Circularity -configuration Debug -destination 'platform=macOS' \
        -derivedDataPath build/Trial BUNDLE_ID=$ID build | grep -E "error:|BUILD" ;;
start)
    shift
    [ -d "$APP" ] || { echo "Run build first." >&2; exit 1; }
    pkill -f "Circularity.app/Contents/MacOS/Circularity" 2>/dev/null || true
    sleep 1
    for service in Desktop Downloads Documents; do
        tccutil reset "SystemPolicy${service}Folder" "$ID" 2>/dev/null | tail -1 || true # fails if macOS has never seen the test app: nothing to reset
    done
    defaults delete "$ID" 2>/dev/null || true
    defaults write "$ID" general.onboardingCompleted -bool true
    defaults write "$ID" general.lastSeenVersion 0.5
    defaults write "$ID" general.launchAtLogin -bool false
    for folder in "${@:-Desktop}"; do
        dir="$HOME/$folder/$NAME"
        [ -e "$dir" ] && { echo "$dir is already there; leaving it alone." >&2; continue; }
        mkdir -p "$dir"
        n=0
        for photo in ".thumbnails/Catalina Sunset.heic" ".wallpapers/Sonoma Horizon/Sonoma Horizon.heic" ".thumbnails/Big Sur Mountains.heic"; do
            n=$((n + 1))
            sips -s format jpeg -s formatOptions 90 -Z 3000 "$PHOTOS/$photo" --out "$dir/Photo $n.jpg" >/dev/null
        done
    done
    date "+%Y-%m-%d %H:%M:%S" > "$STAMP"
    # Through LaunchServices, so macOS judges the app itself and not the Terminal that started it.
    open -n "$APP"
    # `open` alone doesn't always bring a Finder window up, so ask Finder for one and check.
    for folder in "${@:-Desktop}"; do
        osascript -e 'on run a' -e 'tell application "Finder"' -e 'make new Finder window to (POSIX file (item 1 of a) as alias)' \
            -e 'activate' -e 'return "Finder window: " & name of front Finder window' -e 'end tell' -e 'end run' "$HOME/$folder/$NAME"
    done ;;
results)
    /usr/bin/log show --start "$(cat "$STAMP")" --style compact --predicate \
      "(subsystem == '$ID' AND (eventMessage CONTAINS 'Opening the' OR eventMessage CONTAINS 'Drag ended' OR eventMessage CONTAINS 'Hint shown' OR eventMessage CONTAINS 'The centre' OR eventMessage CONTAINS 'result card' OR eventMessage CONTAINS 'answer about' OR eventMessage CONTAINS 'Previews for' OR eventMessage CONTAINS 'Wheel choice' OR eventMessage CONTAINS ' done: ' OR eventMessage CONTAINS ' failed: '))
       OR (subsystem == 'com.apple.TCC' AND eventMessage CONTAINS 'PROMPTING' AND eventMessage CONTAINS '$ID')" \
      | sed -E 's/subject=Sub.*//' | cut -c12-190 ;;
finish)
    pkill -f "Trial/Build/Products/Debug/Circularity.app/Contents/MacOS/Circularity" 2>/dev/null || true
    for folder in Desktop Downloads Documents; do
        dir="$HOME/$folder/$NAME"
        [ -d "$dir" ] && mv "$dir" "$HOME/.Trash/$NAME $folder $(date +%H%M%S)"
    done
    rm -f "$STAMP"
    open -a /Applications/Circularity.app
    echo "The test folders are in the Trash; your own Circularity is open again." ;;
*)  sed -n '2,13p' "$0"; exit 1 ;;
esac
