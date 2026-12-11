#!/usr/bin/env bash
# Builds the Windows game, pushes main, and replaces the download on the "gra" branch.
# "gra" holds one commit only, so old 50 MB builds do not pile up in history.
set -euo pipefail
cd "$(dirname "$0")/.."
[ "$(git branch --show-current)" = main ] || { echo "Not on main"; exit 1; }
[ -z "$(git status --porcelain)" ] || { echo "Commit your changes first"; exit 1; }
GODOT="${GODOT:-/c/Users/radek/Desktop/Godot_v4.7.2-stable_win64.exe}"
mkdir -p build; touch build/.gdignore
rm -f build/Grimhold.exe build/Grimhold.zip
"$GODOT" --headless --path . --export-release Windows build/Grimhold.exe > build/export.log 2>&1
[ -s build/Grimhold.exe ] || { tail build/export.log; exit 1; }
powershell -NoProfile -Command "Compress-Archive -Force build/Grimhold.exe build/Grimhold.zip"
rev=$(git rev-parse --short HEAD)
cat > build/README.md <<EOF
# Grimhold (Windows)

**[Pobierz Grimhold.zip](https://github.com/radekbubala-beep/Grimhold/raw/gra/Grimhold.zip)**, rozpakuj i uruchom \`Grimhold.exe\`.

Wersja: \`$rev\` z $(date +%Y-%m-%d). Wszyscy gracze muszą mieć tę samą wersję.

Gra przez internet: wszyscy dołączają do jednej sieci Radmin VPN. Host: **Kooperacja → Załóż grę**.
Reszta: **Kooperacja → adres IP hosta z Radmina → Dołącz**.
EOF
git push -u origin main
zip=$(git hash-object -w build/Grimhold.zip); md=$(git hash-object -w build/README.md)
tree=$(printf '100644 blob %s\tGrimhold.zip\n100644 blob %s\tREADME.md\n' "$zip" "$md" | git mktree)
git push --force origin "$(git commit-tree "$tree" -m "Grimhold build $rev"):refs/heads/gra"
