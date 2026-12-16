#!/usr/bin/env bash
# Scaffold an internOS workstream for a cold-start kickoff.
#   scaffold.sh <project-dir> <workstream-name> "<one-line scope>"
# Creates workstreams/<name>/ (BRIEF, STATUS, MEMORY, DECISIONS, STAKEHOLDERS,
# RESOURCES, SESSIONS, docs/) and a kickoff checkpoint in <project>/docs/checkpoints/.
# Refuses an existing or archived name, and never overwrites a file.
# Env:
#   INTERNOS_OWNER          owner (default: the project repo's git user.name)
#   INTERNOS_THREAD_ID      exact thread_id from platform metadata, platform:id.
#                           Required on thread-based harnesses (Hermes, OpenClaw).
#   INTERNOS_HARNESS        path binding when INTERNOS_THREAD_ID is unset:
#                           claude-code (default), codex or devin.
#   INTERNOS_CHECKPOINT_LOG optional JSONL file that records the kickoff.
set -euo pipefail
die() { echo "scaffold: $*" >&2; exit 1; }
[ $# -eq 3 ] || { sed -n '2,13p' "$0"; exit 1; }
P=$(CDPATH='' cd -- "$1" >/dev/null 2>&1 && pwd) || die "no such directory: $1"
N="$2"; SCOPE="$3"
[[ "$N" =~ ^[a-z0-9]+(-[a-z0-9]+)*$ ]] || die "name must be kebab-case (a-z, 0-9, single hyphens): $N"
[ -f "$P/PROJECT.md" ] || die "not an internOS project (no PROJECT.md): $P"

D=$(date +%F); PROJ=$(basename "$P")
case "$P" in */projects/*) REL="projects/${P#*/projects/}";; *) REL="projects/$PROJ";; esac
W="$P/workstreams/$N"; A="$P/workstreams/archived/$N"
CK="$P/docs/checkpoints/$D-$N-kickoff.md"
for x in "$W" "$A" "$CK"; do { [ -e "$x" ] || [ -L "$x" ]; } && die "exists: $x"; done

OWNER="${INTERNOS_OWNER:-$(git -C "$P" config user.name 2>/dev/null || true)}"
[ -n "$OWNER" ] || die "set INTERNOS_OWNER (no git user.name for $P)"

if [ -n "${INTERNOS_THREAD_ID:-}" ]; then
  TID="$INTERNOS_THREAD_ID"
  [[ "$TID" =~ ^[a-z-]+:.+ ]] || die "INTERNOS_THREAD_ID must be platform:id, got: $TID"
else
  H="${INTERNOS_HARNESS:-claude-code}"
  case "$H" in
    claude-code|codex|devin) TID="$H:$REL/workstreams/$N" ;;
    *) die "harness '$H' binds by platform thread: set INTERNOS_THREAD_ID to the thread's platform:id" ;;
  esac
fi

# Reserve the names atomically: mkdir and noclobber both fail if another run got there first.
mkdir -p "$P/workstreams" "$P/docs/checkpoints"
mkdir "$W" 2>/dev/null || die "exists: $W"
set -o noclobber
if ! : > "$CK" 2>/dev/null; then rmdir "$W"; die "exists: $CK"; fi
mkdir "$W/docs"

cat > "$W/BRIEF.md" <<B
# BRIEF: $N

thread_id: $TID
project: $PROJ
workstream: $N
owner: $OWNER
status: active
created: $D
last_updated: $D

## Objective

TODO: what done looks like, and why now. Scope at kickoff: $SCOPE

## Problem

TODO: the situation or evidence that triggers this work.

## Scope

### Includes

- TODO (link the tracking issue, if one was filed)

### Excludes

TODO: name the neighbouring workstreams that own the rest.

## Success criteria

TODO

## Rules

TODO: data rules (personal or health data, secrets), branch rules, who approves what.

## Related stakeholders

See STAKEHOLDERS.md.

## Related resources

See RESOURCES.md.
B
cat > "$W/STATUS.md" <<S
# STATUS: $N

Pick-up checkpoint: docs/checkpoints/$D-$N-kickoff.md (from the project root). Read it first.

phase: KICKOFF $D. Nothing built.
owner: $OWNER
last_updated: $D

## Next

1. Read the kickoff checkpoint.
S
printf '# MEMORY: %s\n\n## Durable context\n\n## Key learnings\n\n## Open threads worth remembering\n' "$N" > "$W/MEMORY.md"
printf '# DECISIONS: %s\n\n## %s: workstream opened\n\nTODO: who decided what, and why.\n' "$N" "$D" > "$W/DECISIONS.md"
printf '# STAKEHOLDERS: %s\n\n## Internal\n\n| Name | Role | Responsibility | Channel |\n|------|------|----------------|---------|\n| %s | Owner | | |\n\n## External\n\n| Name | Organization | Relationship | Channel |\n|------|--------------|--------------|---------|\n\n## Notes\n' "$N" "$OWNER" > "$W/STAKEHOLDERS.md"
printf '# RESOURCES: %s\n\n| Resource | Type | Location | Live URL | Owner | Status | Notes |\n|----------|------|----------|----------|-------|--------|-------|\n| Kickoff checkpoint | checkpoint | docs/checkpoints/%s-%s-kickoff.md | | %s | active | read first |\n| Thread | binding | %s | | %s | active | |\n' "$N" "$D" "$N" "$OWNER" "$TID" "$OWNER" > "$W/RESOURCES.md"
printf '# SESSIONS: %s\n\n%s · (setup) · workstream created with workstream-kickoff\n' "$N" "$D" > "$W/SESSIONS.md"
set +o noclobber
cat >> "$CK" <<C
# Checkpoint $D: $N kickoff handoff

Point a fresh session here. Workstream \`$N\` (thread \`$TID\`), owner $OWNER. Nothing is built yet.

## Goal

## Why (the evidence)

## Locked decisions (do NOT re-litigate)

## Code map (verified on <deployed commit or branch> <sha>, <date>)

## Open decisions (ask the owner before building)

## Build order

## Reference files

## Critical don't-forgets

## Pickup line

\`\`\`text
Read docs/checkpoints/$D-$N-kickoff.md, then let's <first step>.
\`\`\`
C

echo "created $W"; echo "checkpoint $CK"
if [ -n "${INTERNOS_CHECKPOINT_LOG:-}" ]; then
  python3 - "$W" "$PROJ" "$N" "$CK" "$SCOPE" "$INTERNOS_CHECKPOINT_LOG" <<'PY' 2>/dev/null || echo "scaffold: warning: kickoff not logged to $INTERNOS_CHECKPOINT_LOG (the workstream was created)" >&2
import json,sys,os,datetime
w,proj,n,ck,scope,log=sys.argv[1:]
e={"ts":datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),"type":"kickoff","cwd":w,"project":proj,"workstream":n,"checkpoint_path":ck,"scope":scope,"summary":"workstream created; nothing built"}
open(os.path.expanduser(log),"a").write(json.dumps(e,ensure_ascii=False)+"\n")
PY
fi
