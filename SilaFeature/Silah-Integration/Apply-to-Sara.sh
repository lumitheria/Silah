#!/bin/bash
# Local integration only. No clone, merge, commit, or push.
set -euo pipefail
SOURCE="$(cd "$(dirname "$0")" && pwd)"
DEST="$HOME/Desktop/Silah-Team"
if [[ ! -d "$DEST/Silah.xcodeproj" ]]; then
  echo "Stop: Silah-Team/Silah.xcodeproj was not found."
  exit 1
fi
BRANCH="$(git -C "$DEST" branch --show-current)"
if [[ "$BRANCH" != "Sara" ]]; then
  echo "Stop: you are on '$BRANCH', not Sara. Nothing was changed."
  exit 1
fi

# Verify all source files, expected destinations, and unchanged baselines first.
while IFS= read -r rel; do
  [[ -n "$rel" ]] || continue
  if [[ ! -f "$SOURCE/$rel" || ! -f "$DEST/$rel" ]]; then
    echo "Stop: missing file: $rel. Nothing was changed."
    exit 1
  fi
done < "$SOURCE/files-to-replace.txt"

for rel in SilaFeature/Services/SilaSpeechService.swift SilaFeature/Services/SilaNameMatcher.swift SilaFeature/Views/SilaAnimatedLogo.swift SilaFeature/Resources/sila_name_aliases.json; do
  if [[ ! -f "$DEST/$rel" ]]; then
    echo "Stop: keep your existing file $rel in the correct folder. Nothing was changed."
    exit 1
  fi
done

if ! (cd "$DEST" && shasum -a 256 -c "$SOURCE/baseline.sha256"); then
  echo "Stop: your local Swift files differ from the uploaded versions. Nothing was changed."
  exit 1
fi

git -C "$DEST" status --short --branch
echo "Only the listed Swift files on your local Sara branch will be replaced."
echo "A backup will be created first. No git push/commit/merge."
read -r -p "Type YES to continue: " answer
if [[ "$answer" != "YES" ]]; then
  echo "Cancelled. Nothing was changed."
  exit 0
fi

BACKUP="$(mktemp -d "$HOME/Desktop/Silah-Sara-backup.XXXXXX")"
while IFS= read -r rel; do
  [[ -n "$rel" ]] || continue
  mkdir -p "$BACKUP/$(dirname "$rel")"
  cp -p "$DEST/$rel" "$BACKUP/$rel"
done < "$SOURCE/files-to-replace.txt"

echo "Backup: $BACKUP"
while IFS= read -r rel; do
  [[ -n "$rel" ]] || continue
  cp -p "$SOURCE/$rel" "$DEST/$rel"
done < "$SOURCE/files-to-replace.txt"

echo "Done locally on Sara. Open Silah.xcodeproj and check target membership."
git -C "$DEST" status --short --branch
