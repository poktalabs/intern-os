#!/usr/bin/env bash
#
# commit-state.sh: commit and push internOS state changes (STATUS, SESSIONS,
# MEMORY, DECISIONS, HANDOFFs, checkpoints) for one scope, and nothing else.
#
# Usage: commit-state.sh <scope-dir> "<commit message>"
#
# - Stages only internOS state files under <scope-dir>; any other change is
#   reported and left alone (code goes through a feat/ branch and a PR instead).
# - Refuses to commit secret-looking strings or phone numbers.
# - Rebases on the remote and pushes; if the push is rejected it rebases and
#   retries once. A rebase conflict stops with exit 4 and leaves nothing pushed.
#
# Exit: 0 pushed (or nothing to commit), 2 usage, 3 refused (secret/phone), 4 conflict or push failed.

set -uo pipefail
DIR="${1:?usage: commit-state.sh <scope-dir> <message>}"
MSG="${2:?usage: commit-state.sh <scope-dir> <message>}"
TOP="$(git -C "$DIR" rev-parse --show-toplevel 2>/dev/null)" || { echo "not in a git repo: $DIR"; exit 2; }
REL="$(cd "$DIR" && pwd -P)"; REL="${REL#"$(cd "$TOP" && pwd -P)"}"; REL="${REL#/}"

ALLOWED='(^|/)(BRIEF|STATUS|DECISIONS|SESSIONS|MEMORY|TICK|PROJECT|AGENTS|CONTEXT|CONTEXT-BRIEF|GLOSSARY|STAKEHOLDERS|RESOURCES|REGISTRY)\.md$|(^|/)handoffs/|(^|/)docs/checkpoints/'

changed="$(git -C "$TOP" status --porcelain=v1 --untracked-files=all -- "${REL:-.}" | cut -c4- | sed 's/.* -> //')"
[[ -z "$changed" ]] && { echo "nothing to commit under ${REL:-.}"; exit 0; }
state="$(printf '%s\n' "$changed" | grep -E "$ALLOWED" || true)"
other="$(printf '%s\n' "$changed" | grep -vE "$ALLOWED" || true)"
[[ -n "$other" ]] && { echo "left alone (not internOS state):"; printf '  %s\n' $other; }
[[ -z "$state" ]] && { echo "no internOS state changes to commit"; exit 0; }

printf '%s\n' "$state" | while IFS= read -r f; do git -C "$TOP" add -A -- "$f"; done

diff="$(git -C "$TOP" diff --cached -U0 | grep '^+' | grep -v '^+++')"
if printf '%s' "$diff" | grep -qE '(\bsk-(proj|ant|live)-[A-Za-z0-9_-]{20,}|rnd_[A-Za-z0-9]{20,}|gh[pousr]_[A-Za-z0-9]{30,}|github_pat_[A-Za-z0-9_]{30,}|xox[bp]-[A-Za-z0-9-]{20,}|AKIA[0-9A-Z]{16}|-----BEGIN [A-Z ]*PRIVATE KEY|[0-9]{8,10}:AA[A-Za-z0-9_-]{30,})'; then
    git -C "$TOP" reset --quiet; echo "REFUSED: a secret-looking string is in the change. Remove it and retry."; exit 3
fi
# Drop dates and times first, then look for a 10-digit phone (optionally +52).
if printf '%s' "$diff" \
   | sed -E 's/[0-9]{4}-[0-9]{2}-[0-9]{2}(T[0-9:]+([+-][0-9:]+|Z)?)?//g' \
   | grep -qE '(^|[^0-9])(\+?52[ .-]?)?\(?[0-9]{2,3}\)?[ .-]?[0-9]{3,4}[ .-]?[0-9]{4}([^0-9]|$)'; then
    git -C "$TOP" reset --quiet; echo "REFUSED: something that looks like a phone number is in the change. Personal data stays in the CRM."; exit 3
fi

git -C "$TOP" commit --quiet -m "$MSG" || { echo "commit failed"; exit 4; }
git -C "$TOP" rev-parse --abbrev-ref '@{u}' >/dev/null 2>&1 || { echo "committed $(git -C "$TOP" log -1 --format=%h) (no upstream, not pushed)"; exit 0; }
for attempt in 1 2; do
    git -C "$TOP" pull --quiet --rebase --autostash >/dev/null 2>&1 || { git -C "$TOP" rebase --abort 2>/dev/null; echo "CONFLICT rebasing on the remote; nothing pushed. Pull, resolve, retry."; exit 4; }
    if git -C "$TOP" push --quiet 2>/dev/null; then echo "pushed $(git -C "$TOP" log -1 --format='%h %s')"; exit 0; fi
done
echo "push rejected twice; nothing lost locally, retry later"; exit 4
