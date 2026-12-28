#!/bin/sh
# Builds the public website: wraps website/index.html (the source, also used
# for the Claude preview) into a complete page in website/public/ with an icon
# and link-preview tags. Upload that folder to GitHub Pages or any static host.
#
#   scripts/build-website.sh              page only
#   scripts/build-website.sh --with-dmg   also copies dist/Circularity.dmg into the
#                                         site, and the Download button links to it
#                                         (Cloudflare Pages allows files up to 25 MB)
#   DOWNLOAD_URL=https://… scripts/build-website.sh   link to a DMG hosted elsewhere
#
# Without either, a GitHub "origin" remote is used to make a "latest release"
# link; with none of these, the Download button says the release is coming soon.
set -eu
cd "$(dirname "$0")/.."

URL="${DOWNLOAD_URL:-}"
mkdir -p website/public
rm -f website/public/Circularity.dmg
# The product pictures the page shows.
rm -rf website/public/assets && cp -R website/assets website/public/assets
# Wheel Studio is its own complete page.
cp website/studio.html website/public/studio.html
if [ "${1:-}" = "--with-dmg" ]; then
    [ -f dist/Circularity.dmg ] || { echo "build-website.sh: dist/Circularity.dmg not found. Run scripts/release.sh first." >&2; exit 1; }
    cp dist/Circularity.dmg website/public/Circularity.dmg
    URL="${URL:-Circularity.dmg}"
fi
if [ -z "$URL" ] && REMOTE=$(git remote get-url origin 2>/dev/null); then
    SLUG=$(printf '%s' "$REMOTE" | sed -E 's#^(git@github\.com:|https://github\.com/)##; s#\.git$##')
    case "$REMOTE" in *github.com*) URL="https://github.com/$SLUG/releases/latest/download/Circularity.dmg" ;; esac
fi
# Old links to /Circularity.dmg on the site follow the download (Cloudflare Pages reads _redirects).
rm -f website/public/_redirects
case "$URL" in https://*) printf '/Circularity.dmg %s 302\n' "$URL" > website/public/_redirects ;; esac
# The update feed (scripts/release.sh writes it, signed): the app's UPDATE_FEED_URL points here.
if [ -f dist/appcast.json ]; then cp dist/appcast.json website/public/appcast.json; fi
find website/public -name .DS_Store -delete

SIZE=""
[ -f dist/Circularity.dmg ] && SIZE=$(stat -f %z dist/Circularity.dmg 2>/dev/null || stat -c %s dist/Circularity.dmg)
# What Finder shows for the installed app: the sum of its files.
APPSIZE=""
[ -d dist/Circularity.app ] && APPSIZE=$(find dist/Circularity.app -type f -exec stat -f %z {} + | awk '{ t += $1 } END { print t }')
python3 scripts/build_site.py "$URL" "$SIZE" "$APPSIZE"
