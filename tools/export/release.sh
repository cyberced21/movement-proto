#!/bin/sh
## Releases a build, the same way project-serotonin does: build the playtest zip, put it on a
## GitHub release of this repo, and (once there is a Discord) post the download link there.
##   sh tools/export/release.sh v0.2 "Short title" notes.md
## - The tag goes on the current commit (full sha), so commit first.
## - Needs the GitHub CLI (gh) signed in, and this repo pushed to GitHub.
## - Discord: put a webhook URL in ~/.config/movement-proto/discord_webhook (outside the repo:
##   it's secret, never commit it). No file, no post.
set -e
TAG="$1"; TITLE="$2"; NOTES="$3"
if [ -z "$TAG" ] || [ -z "$TITLE" ] || [ ! -f "$NOTES" ]; then
	echo "usage: sh tools/export/release.sh <tag> <title> <notes.md>"; exit 1
fi
cd "$(dirname "$0")/../.."
if [ -n "$(git status --porcelain --untracked-files=no)" ]; then
	echo "commit or stash your changes first: the build must match the tagged commit"; exit 1
fi
sh tools/export/export_playtest.sh
SHA="$(git rev-parse HEAD)"
gh release create "$TAG" build/MovementPrototype-playtest.zip --target "$SHA" --title "$TAG: $TITLE" --notes-file "$NOTES"
REPO="$(gh repo view --json nameWithOwner -q .nameWithOwner)"
URL="https://github.com/$REPO/releases/download/$TAG/MovementPrototype-playtest.zip"
echo "download: $URL"
HOOK="$HOME/.config/movement-proto/discord_webhook"
if [ -f "$HOOK" ]; then
	MSG="$(python -c 'import json,sys; print(json.dumps({"content": "**Movement prototype " + sys.argv[1] + ": " + sys.argv[2] + "**\nDownload: " + sys.argv[3] + "\nNotes: <https://github.com/" + sys.argv[4] + "/releases/tag/" + sys.argv[1] + ">"}))' "$TAG" "$TITLE" "$URL" "$REPO")"
	CODE="$(curl -s -o /dev/null -w "%{http_code}" -H "Content-Type: application/json" -d "$MSG" "$(cat "$HOOK")")"
	echo "discord: $CODE"
fi
rm -rf build  # the zip is on GitHub now; don't keep copies around
