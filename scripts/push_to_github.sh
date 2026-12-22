#!/usr/bin/env bash
# Push OsjaVPN source to a GitHub repository so GitHub Actions builds APK & IPA automatically.
#
# Usage:
#   bash scripts/push_to_github.sh https://github.com/YOUR_USERNAME/OsjaVPN.git
set -euo pipefail

REPO_URL="${1:-}"
if [ -z "$REPO_URL" ]; then
  echo "Usage: bash scripts/push_to_github.sh https://github.com/YOUR_USERNAME/OsjaVPN.git"
  exit 1
fi

if ! command -v git >/dev/null 2>&1; then
  echo "Git is not installed. Install Git first: https://git-scm.com/downloads"
  exit 1
fi

# Run from the repository root (parent of scripts/).
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
cd "$PROJECT_ROOT"

if [ ! -d .git ]; then
  git init
fi
git branch -M main
git add .
if git diff --cached --quiet; then
  echo "No new changes to commit."
else
  git -c user.name="${GIT_AUTHOR_NAME:-OsjaVPN Builder}" -c user.email="${GIT_AUTHOR_EMAIL:-osjavpn@users.noreply.github.com}" \
    commit -m "OsjaVPN: Flutter VPN app, Telegram group gate, GitHub Actions builds"
fi

if git remote get-url origin >/dev/null 2>&1; then
  git remote set-url origin "$REPO_URL"
else
  git remote add origin "$REPO_URL"
fi

git push -u origin main

echo ""
echo "Pushed! Open $REPO_URL/actions to watch the APK & IPA builds."
