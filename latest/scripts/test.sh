#!/usr/bin/env bash
# End-to-end test for sync.sh, latest.sh and commit-state.sh against throwaway bare repos.
set -uo pipefail
S="$(cd "$(dirname "$0")" && pwd -P)"
T="$(cd "$(mktemp -d)" && pwd -P)"; trap 'rm -rf "$T"' EXIT
PASS=0; FAIL=0
ok()  { PASS=$((PASS+1)); }
bad() { FAIL=$((FAIL+1)); echo "FAIL: $*"; }
check() { local d="$1"; shift; if "$@"; then ok; else bad "$d"; fi; }
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t
git config --global init.defaultBranch >/dev/null 2>&1 || export GIT_CONFIG_PARAMETERS="'init.defaultBranch=main'"

# A project repo "acme" in workspace "ws", with state files, a code dir and raw material.
mkdir -p "$T/seed/workstreams/alpha/handoffs" "$T/seed/workstreams/alpha/raw" "$T/seed/code/app" "$T/seed/docs/checkpoints"
cd "$T/seed" && git init -q -b main
printf '# PROJECT\n' > PROJECT.md
printf 'thread_id: claude-code:projects/acme/workstreams/alpha\n' > workstreams/alpha/BRIEF.md
printf '# STATUS\nupdated: 2026-12-09\nState: testing\n' > workstreams/alpha/STATUS.md
printf 'secret notes\n' > workstreams/alpha/raw/call-notes.txt
printf 'console.log(1)\n' > code/app/index.js
printf '# cp\n' > docs/checkpoints/2026-12-09-checkpoint.md
cat > workstreams/alpha/handoffs/HANDOFF-2026-12-09-1700-duki-do-thing.md <<'EOF'
---
internos_handoff: peer-v1
from: claude-code
to: duki
status: open
claimed_by:
---
# job
EOF
cat > workstreams/alpha/handoffs/HANDOFF-2026-12-09-1701-codex-other.md <<'EOF'
---
from: claude-code
to: codex
status: open
---
EOF
git add -A && git commit -qm seed
git clone -q --bare "$T/seed" "$T/acme.git"

printf 'ws/projects/acme\t%s\n' "$T/acme.git" > "$T/repos.tsv"
export REPOS_TSV="$T/repos.tsv"
mkdir -p "$T/root/ws/projects"

# sync: sparse clone has state files, not code or raw material
out="$(INTERNOS_ROOT="$T/root" bash "$S/sync.sh")"
P="$T/root/ws/projects/acme"
check "sync clones" grep -q "cloned ws/projects/acme" <<< "$out"
check "STATUS present" test -f "$P/workstreams/alpha/STATUS.md"
check "handoff present" test -f "$P/workstreams/alpha/handoffs/HANDOFF-2026-12-09-1700-duki-do-thing.md"
check "checkpoint present" test -f "$P/docs/checkpoints/2026-12-09-checkpoint.md"
check "code absent" test ! -e "$P/code/app/index.js"
check "raw absent" test ! -e "$P/workstreams/alpha/raw/call-notes.txt"

# latest: every scope form resolves, --for filters handoffs
L() { INTERNOS_ROOT="$T/root" INTERNOS_CHECKPOINT_LOG=/nonexistent bash "$S/latest.sh" "$@"; }
for scope in ws/acme/alpha acme/alpha alpha "$P/workstreams/alpha"; do
    check "workstream scope $scope" grep -q "MODE: workstream" <<< "$(L "$scope")"
done
check "project scope" grep -q "MODE: project" <<< "$(L acme)"
check "workspace scope" grep -q "MODE: workspace" <<< "$(L ws)"
o="$(L --for duki alpha)"
check "duki handoff listed" grep -q "HANDOFF-2026-12-09-1700-duki-do-thing" <<< "$o"
check "codex handoff hidden" bash -c '! grep -q codex-other <<< "$1"' _ "$o"
check "binding ok" bash -c '! grep -q WARNING <<< "$1"' _ "$o"
check "status pointer fallback" grep -q "newest project checkpoint" <<< "$o"
L nope >/dev/null 2>&1; check "unknown scope exits 2" test $? -eq 2

# latest: a sibling workstream's newer checkpoint does not leak into this one
mkdir -p "$P/workstreams/beta"
printf 'thread_id: claude-code:projects/acme/workstreams/beta\n' > "$P/workstreams/beta/BRIEF.md"
printf '# cp beta\n' > "$P/docs/checkpoints/2026-12-10-beta-kickoff.md"
LOGF="$T/checkpoint-log.jsonl"
printf '{"ts":"2026-12-09T10:00:00Z","workstream":"alpha","checkpoint_path":"%s","summary":"alpha cp"}\n' "$P/docs/checkpoints/2026-12-09-checkpoint.md" > "$LOGF"
printf '{"ts":"2026-12-10T10:00:00Z","workstream":"beta","checkpoint_path":"%s","summary":"beta cp"}\n' "$P/docs/checkpoints/2026-12-10-beta-kickoff.md" >> "$LOGF"
o="$(INTERNOS_ROOT="$T/root" INTERNOS_CHECKPOINT_LOG="$LOGF" bash "$S/latest.sh" alpha)"
check "workstream shows its own logged checkpoint" grep -q "logged: .*2026-12-09-checkpoint.md" <<< "$o"
check "sibling checkpoint hidden" bash -c '! grep -q "beta-kickoff" <<< "$1"' _ "$o"
rm -rf "$P/workstreams/beta" "$P/docs/checkpoints/2026-12-10-beta-kickoff.md"

# commit-state: refuses phones and secrets, ignores non-state files, pushes state
W="$P/workstreams/alpha"
printf 'call +52 55 1234 5678\n' >> "$W/STATUS.md"
bash "$S/commit-state.sh" "$W" "docs: phone" >/dev/null; check "refuses phone" test $? -eq 3
git -C "$P" checkout -q -- workstreams/alpha/STATUS.md
printf 'token ghp_%s\n' "abcdefghijklmnopqrstuvwxyz0123456789" >> "$W/STATUS.md"
bash "$S/commit-state.sh" "$W" "docs: secret" >/dev/null; check "refuses secret" test $? -eq 3
git -C "$P" checkout -q -- workstreams/alpha/STATUS.md
printf 'updated 2026-12-09T17:00-06:00, 2,416 files\n' >> "$W/STATUS.md"
printf 'x\n' > "$W/scratch.txt"
out="$(bash "$S/commit-state.sh" "$W" "docs(status): update")"
check "dates are not phones; pushes" grep -q "^pushed" <<< "$out"
check "non-state left alone" grep -q "scratch.txt" <<< "$out"
check "scratch not committed" bash -c '! git -C "$1" ls-tree -r HEAD --name-only | grep -q scratch.txt' _ "$P"

# claim race: a second clone claims first; ours must hit a conflict and push nothing
git clone -q "$T/acme.git" "$T/other"
H=workstreams/alpha/handoffs/HANDOFF-2026-12-09-1700-duki-do-thing.md
sed -i.bak 's/^status: open/status: claimed/; s/^claimed_by:.*/claimed_by: codex/' "$T/other/$H" && rm "$T/other/$H.bak"
git -C "$T/other" commit -qam "claim" && git -C "$T/other" push -q
sed -i.bak 's/^status: open/status: claimed/; s/^claimed_by:.*/claimed_by: duki/' "$P/$H" && rm "$P/$H.bak"
bash "$S/commit-state.sh" "$W" "chore(handoff): duki claims" >/dev/null; rc=$?
check "losing claim conflicts (exit 4)" test "$rc" -eq 4
check "remote keeps the winner" bash -c 'git --git-dir="$1" show HEAD:"$2" | grep -q "claimed_by: codex"' _ "$T/acme.git" "$H"

# sync pulls new commits on a second run
git -C "$P" reset -q --hard '@{u}'
out="$(INTERNOS_ROOT="$T/root" bash "$S/sync.sh")"
check "sync updates" grep -q "updated ws/projects/acme" <<< "$out"
check "pulled the winner" grep -q "claimed_by: codex" "$P/$H"

echo "latest tests: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
