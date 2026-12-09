#!/usr/bin/env bash
# Scaffold an internOS workstream (no tick commands) for a cold-start kickoff.
#   scaffold.sh <project-dir> <workstream-name> "<one-line scope>"
# Creates workstreams/<name>/{BRIEF,STATUS,DECISIONS,SESSIONS}.md and docs/,
# and a kickoff checkpoint stub in <project>/docs/checkpoints/. Refuses to overwrite.
# Env: INTERNOS_OWNER (default: git user.name), INTERNOS_HARNESS (thread_id prefix,
# default claude-code), INTERNOS_CHECKPOINT_LOG (JSONL kickoff log; default
# ~/.claude/checkpoint-log.jsonl when that file exists, else no log).
set -euo pipefail
[ $# -eq 3 ] || { sed -n '2,9p' "$0"; exit 1; }
P=$(cd "$1" && pwd); N="$2"; SCOPE="$3"
case "$N" in *[!a-z0-9-]*|"") echo "name must be kebab-case" >&2; exit 1;; esac
[ -f "$P/PROJECT.md" ] || { echo "not an internOS project (no PROJECT.md): $P" >&2; exit 1; }
W="$P/workstreams/$N"; [ -e "$W" ] && { echo "exists: $W" >&2; exit 1; }
D=$(date +%F); PROJ=$(basename "$P")
OWNER="${INTERNOS_OWNER:-$(git config user.name 2>/dev/null || true)}"
[ -n "$OWNER" ] || { echo "set INTERNOS_OWNER (no git user.name found)" >&2; exit 1; }
HARNESS="${INTERNOS_HARNESS:-claude-code}"
LOG="${INTERNOS_CHECKPOINT_LOG:-}"
[ -z "$LOG" ] && [ -f "$HOME/.claude/checkpoint-log.jsonl" ] && LOG="$HOME/.claude/checkpoint-log.jsonl"
REL="projects/${P#*/projects/}"; REL="${REL%/}"
CK="$P/docs/checkpoints/$D-$N-kickoff.md"; [ -e "$CK" ] && { echo "exists: $CK" >&2; exit 1; }
mkdir -p "$W/docs" "$P/docs/checkpoints"
cat > "$W/BRIEF.md" <<B
# BRIEF: $N

thread_id: $HARNESS:$REL/workstreams/$N
project: $PROJ
workstream: $N
owner: $OWNER
status: active
created: $D
last_updated: $D

## Objective

TODO: what done looks like, and why now.

## In scope

- TODO (link the tracking issue)

## Out of scope

TODO: name the neighbouring workstreams that own the rest.

## Rules

TODO: data rules (PHI), branch rules, who approves what.
B
cat > "$W/STATUS.md" <<S
# STATUS: $N

> **Pick-up checkpoint:** ../../docs/checkpoints/$D-$N-kickoff.md (read it first)

phase: KICKOFF $D. Nothing built.
owner: $OWNER
last_updated: $D

## Next

1. Read the kickoff checkpoint.
S
printf '# DECISIONS: %s\n\n## %s: workstream opened\n\nTODO: who decided what, and why.\n' "$N" "$D" > "$W/DECISIONS.md"
printf '# SESSIONS: %s\n\n%s · (setup) · workstream created with workstream-kickoff\n' "$N" "$D" > "$W/SESSIONS.md"
cat > "$CK" <<C
# Checkpoint $D: $N kickoff handoff

Point a fresh session here. Workstream \`$N\` (thread \`$HARNESS:$REL/workstreams/$N\`), owner $OWNER. Nothing is built yet.

## Goal

## Why (the evidence)

## Locked decisions (do NOT re-litigate)

## Code map (verified on <branch> <sha>, <date>)

## Open decisions (ask the owner before building)

## Build order

## Reference files

## Critical don't-forgets

## Pickup line

\`\`\`text
Read docs/checkpoints/$D-$N-kickoff.md, then let's <first step>.
\`\`\`
C
[ -n "$LOG" ] && python3 - "$W" "$PROJ" "$N" "$CK" "$SCOPE" "$LOG" <<'PY'
import json,sys,os,datetime
w,proj,n,ck,scope,log=sys.argv[1:]
e={"ts":datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),"type":"kickoff","cwd":w,"project":proj,"workstream":n,"checkpoint_path":ck,"scope":scope,"summary":"workstream created; nothing built"}
open(os.path.expanduser(log),"a").write(json.dumps(e,ensure_ascii=False)+"\n")
PY
echo "created $W"; echo "checkpoint $CK"
