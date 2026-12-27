#!/bin/sh
# Does dropping a file on the wheel let the app read it without macOS asking for the folder?
# By hand, because only a real drag counts.
#
#   scripts/drop-access-test.sh start     quits Circularity, resets its Desktop/Downloads/Documents access, puts
#                                         test files in each folder and opens the test build (needs a Debug build)
#   scripts/drop-access-test.sh results   what happened to each drop, and whether macOS showed a prompt
#   scripts/drop-access-test.sh finish    closes the test build, removes the test files, opens the installed app
set -eu
cd "$(dirname "$0")/.."
APP="$PWD/build/DerivedData/Build/Products/Debug/Circularity.app"
ID=com.kunal.circularity
NAME="Circularity drop test"
STAMP="${TMPDIR:-/tmp}/circularity-drop-test.start"
FOLDERS="Desktop Downloads Documents"

case "${1:-}" in
start)
    [ -d "$APP" ] || { echo "Build the Debug app first." >&2; exit 1; }
    pkill -f "Circularity.app/Contents/MacOS/Circularity" 2>/dev/null || true
    sleep 1
    for service in Desktop Downloads Documents; do tccutil reset "SystemPolicy${service}Folder" "$ID"; done
    for folder in $FOLDERS; do
        dir="$HOME/$folder/$NAME"
        [ -e "$dir" ] && { echo "$dir already exists: run finish first." >&2; exit 1; }
        mkdir -p "$dir/A folder"
        for n in one two three four; do sips -s format jpeg website/assets/cutout.jpg --out "$dir/$n.jpg" >/dev/null; done
        cp "$dir/one.jpg" "$dir/A folder/inside.jpg"
    done
    date "+%Y-%m-%d %H:%M:%S" > "$STAMP"
    # Through LaunchServices, so macOS judges the app itself and not the Terminal that started it.
    open -n --env CIRCULARITY_DROP_PROBE=1 "$APP"
    open "$HOME/Desktop/$NAME"
    echo "Ready." ;;
results)
    /usr/bin/log show --start "$(cat "$STAMP")" --style compact --predicate \
      "(subsystem == '$ID' AND (eventMessage CONTAINS 'PROBE' OR eventMessage CONTAINS 'Opening the' OR eventMessage CONTAINS 'Drop not delivered' OR eventMessage CONTAINS ' done: ' OR eventMessage CONTAINS ' failed: '))
       OR (subsystem == 'com.apple.TCC' AND eventMessage CONTAINS 'PROMPTING' AND eventMessage CONTAINS '$ID')
       OR (process == 'tccd' AND eventMessage CONTAINS 'AUTHREQ_CTX' AND eventMessage MATCHES '.*SystemPolicy(Desktop|Downloads|Documents)Folder.*')" \
      | sed -E 's/^([0-9-]+ [0-9:.]+) +[A-Za-z]+ +([A-Za-z]+)\[[^]]*\] (\[[^]]*\] )?/\1 \2: /' | cut -c12-230 ;;
finish)
    pkill -f "Debug/Circularity.app/Contents/MacOS/Circularity" 2>/dev/null || true
    for folder in $FOLDERS; do
        dir="$HOME/$folder/$NAME"
        [ -d "$dir" ] && mv "$dir" "$HOME/.Trash/$NAME $folder $(date +%H%M%S)"
    done
    rm -f "$STAMP"
    open -a /Applications/Circularity.app
    echo "Test files are in the Trash; your own Circularity is open again." ;;
*)  sed -n '2,10p' "$0"; exit 1 ;;
esac
