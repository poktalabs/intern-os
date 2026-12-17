#!/usr/bin/env bash
# Scaffold an internOS workstream for a cold-start kickoff.
#   scaffold.sh <project-dir> <workstream-name> "<one-line scope>"
# Creates workstreams/<name>/ (BRIEF, STATUS, MEMORY, DECISIONS, STAKEHOLDERS,
# RESOURCES, SESSIONS, docs/) and a kickoff checkpoint in <project>/docs/checkpoints/.
# Refuses an existing, archived or reserved name and never overwrites a file;
# a failed run removes only what it created.
# Env:
#   INTERNOS_OWNER          owner (default: the project repo's git user.name)
#   INTERNOS_THREAD_ID      the thread's platform:id from platform metadata.
#                           Required on thread-bound harnesses (Hermes, OpenClaw).
#   INTERNOS_HARNESS        claude-code, codex or devin: path binding. Alone it is
#                           the primary thread_id (default claude-code); with
#                           INTERNOS_THREAD_ID it becomes thread_id_<harness>.
#   INTERNOS_TASK_ID        tick task id for this workstream (recorded in RESOURCES)
#   INTERNOS_CHECKPOINT_LOG optional JSONL file that records the kickoff.
#   INTERNOS_CHECK_ONLY=1   validate name and binding, write nothing, exit 0 if free.
set -euo pipefail
die() { echo "scaffold: $*" >&2; exit 1; }
[ $# -eq 3 ] || { sed -n '2,17p' "$0"; exit 1; }
P=$(CDPATH='' cd -- "$1" >/dev/null 2>&1 && pwd) || die "no such directory: $1"
N="$2"; SCOPE="$3"
[[ "$N" =~ ^[a-z0-9]+(-[a-z0-9]+)*$ ]] || die "name must be kebab-case (a-z, 0-9, single hyphens): $N"
[ "$N" != "archived" ] || die "'archived' is reserved for retired workstreams"
[ -f "$P/PROJECT.md" ] || die "not an internOS project (no PROJECT.md): $P"

D=$(date +%F); PROJ=$(basename "$P")
case "$P" in */projects/*) ROOT="${P%%/projects/*}"; REL="projects/${P#*/projects/}";; *) ROOT=$(dirname "$P"); REL="projects/$PROJ";; esac
W="$P/workstreams/$N"; A="$P/workstreams/archived/$N"
CK="$P/docs/checkpoints/$D-$N-kickoff.md"
for x in "$W" "$A" "$CK"; do { [ -e "$x" ] || [ -L "$x" ]; } && die "exists: $x"; done

OWNER="${INTERNOS_OWNER:-$(git -C "$P" config user.name 2>/dev/null || true)}"
[ -n "$OWNER" ] || die "set INTERNOS_OWNER (no git user.name for $P)"

# --- Binding: primary thread_id, plus a harness sibling when both are given ---
PATHBIND() { case "$1" in claude-code|codex|devin) echo "$1:$REL/workstreams/$N";; *) return 1;; esac; }
SIB_KEY=""; SIB=""
if [ -n "${INTERNOS_THREAD_ID:-}" ]; then
  TID="$INTERNOS_THREAD_ID"
  [[ "$TID" =~ ^[a-z-]+:.+ ]] || die "INTERNOS_THREAD_ID must be platform:id, got: $TID"
  if [ -n "${INTERNOS_HARNESS:-}" ]; then
    SIB=$(PATHBIND "$INTERNOS_HARNESS") || die "INTERNOS_HARNESS must be claude-code, codex or devin"
    SIB_KEY="thread_id_$(echo "$INTERNOS_HARNESS" | tr '-' '_')"
  fi
else
  H="${INTERNOS_HARNESS:-claude-code}"
  TID=$(PATHBIND "$H") || die "harness '$H' binds by platform thread: set INTERNOS_THREAD_ID to the thread's platform:id"
fi

# --- Thread uniqueness across the workspace (shared-inbox projects excepted) ---
shared_ok() { # $1 = project dir; true if it opts in to shared thread ids for this platform
  local pm="$1/PROJECT.md" on plats plat="${TID%%:*}"
  case "$plat" in discord|slack) return 1;; esac   # thread-native: never shared (as sync-check)
  [ -f "$pm" ] || return 1
  on=$(sed -n 's/^shared_thread_ids:[[:space:]]*//p' "$pm" | head -1 | sed 's/#.*//; s/["'\'' ]//g' | tr 'A-Z' 'a-z')
  plats=$(sed -n 's/^shared_thread_platforms:[[:space:]]*//p' "$pm" | head -1 | sed 's/#.*//' | tr -d '[:space:]"'\''' | tr 'A-Z' 'a-z')
  [ "$on" = "true" ] && [[ ",$plats," == *",$plat,"* ]]
}
if [ -d "$ROOT/projects" ]; then
  while IFS= read -r b; do
    for v in "$TID" ${SIB:+"$SIB"}; do
      if sed -n 's/^[* ]*thread_id[a-z_]*[*:]*[[:space:]]*//p' "$b" | sed 's/[[:space:]]*$//' | grep -qxF -- "$v"; then
        owner_proj="${b%%/workstreams/*}"
        if [ "$v" = "$TID" ] && [ "$owner_proj" = "$P" ] && shared_ok "$P"; then continue; fi
        die "thread already bound: $v in $b"
      fi
    done
  done < <(find "$ROOT/projects" -path '*/workstreams/*' -name BRIEF.md 2>/dev/null)
fi

if [ "${INTERNOS_CHECK_ONLY:-}" = "1" ]; then echo "free: $N ($TID${SIB:+, $SIB})"; exit 0; fi

# --- Reserve atomically; roll back only what this run created ---
MADE_W=""; MADE_CK=""; DONE=""
cleanup() { [ -n "$DONE" ] && return; [ -n "$MADE_W" ] && rm -rf "$W"; [ -n "$MADE_CK" ] && rm -f "$CK"; return 0; }
trap cleanup EXIT
mkdir -p "$P/workstreams" "$P/docs/checkpoints"
mkdir "$W" 2>/dev/null || die "exists: $W"; MADE_W=1
set -o noclobber
: > "$CK" 2>/dev/null || die "exists: $CK"; MADE_CK=1
mkdir "$W/docs"

UP=".."   # STATUS points at the checkpoint relative to the workstream folder
PTR="$UP/$UP/docs/checkpoints/$D-$N-kickoff.md"
TASK="${INTERNOS_TASK_ID:-TODO: tick add \"<task>\" --tag $N}"

cat > "$W/BRIEF.md" <<B
# BRIEF: $N

thread_id: $TID
${SIB_KEY:+$SIB_KEY: $SIB
}project: $PROJ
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

- TODO (link the tracking issue or task)

### Excludes

TODO: name the neighbouring workstreams that own the rest.

## Success criteria

TODO

## Appetite

TODO: maximum time or effort.

## Rules

TODO: data rules (personal or health data, secrets), branch rules, who approves what.

## Related stakeholders

See STAKEHOLDERS.md.

## Related resources

See RESOURCES.md.
B
cat > "$W/STATUS.md" <<S
# STATUS: $N

> **Pick-up checkpoint:** $PTR (read it first)

phase: KICKOFF $D. Nothing built.
owner: $OWNER
last_updated: $D

## Next

1. Read the kickoff checkpoint.
S
printf '# MEMORY: %s\n\n## Durable context\n\n## Key learnings\n\n## Open threads worth remembering\n' "$N" > "$W/MEMORY.md"
printf '# DECISIONS: %s\n\n## %s: workstream opened\n\nTODO: who decided what, and why.\n' "$N" "$D" > "$W/DECISIONS.md"
printf '# STAKEHOLDERS: %s\n\n## Internal\n\n| Name | Role | Responsibility | Channel |\n|------|------|----------------|---------|\n| %s | Owner | | |\n\n## External\n\n| Name | Organization | Relationship | Channel |\n|------|--------------|--------------|---------|\n\n## Notes\n' "$N" "$OWNER" > "$W/STAKEHOLDERS.md"
{
  printf '# RESOURCES: %s\n\n| Resource | Type | Location | Live URL | Owner | Status | Notes |\n|----------|------|----------|----------|-------|--------|-------|\n' "$N"
  printf '| Kickoff checkpoint | checkpoint | %s | | %s | active | read first |\n' "$PTR" "$OWNER"
  printf '| Task | tick | %s | | %s | active | |\n' "$TASK" "$OWNER"
  printf '| Thread | binding | %s | | %s | active | primary |\n' "$TID" "$OWNER"
  if [ -n "$SIB" ]; then printf '| Thread | binding | %s | | %s | active | %s |\n' "$SIB" "$OWNER" "$SIB_KEY"; fi
} > "$W/RESOURCES.md"
printf '# SESSIONS: %s\n\n%s · (setup) · workstream created with workstream-kickoff\n' "$N" "$D" > "$W/SESSIONS.md"
set +o noclobber
cat >> "$CK" <<C
# Checkpoint $D: $N kickoff handoff

Point a fresh session here. Workstream \`$N\` (thread \`$TID\`), owner $OWNER. Nothing is built yet.

## Goal

## Why (the evidence)

## Locked decisions (do NOT re-litigate)

## Code map (verified on <deployed revision> <sha>, <date>)

## Open decisions (ask the owner before building)

## Build order

## Reference files

## Critical don't-forgets

## Pickup line

\`\`\`text
Read docs/checkpoints/$D-$N-kickoff.md, then let's <first step>.
\`\`\`
C
DONE=1

echo "created $W"; echo "checkpoint $CK"
if [ -n "${INTERNOS_CHECKPOINT_LOG:-}" ]; then
  python3 - "$W" "$PROJ" "$N" "$CK" "$SCOPE" "$INTERNOS_CHECKPOINT_LOG" <<'PY' 2>/dev/null || echo "scaffold: warning: kickoff not logged to $INTERNOS_CHECKPOINT_LOG (the workstream was created)" >&2
import json,sys,os,datetime
w,proj,n,ck,scope,log=sys.argv[1:]
e={"ts":datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),"type":"kickoff","cwd":w,"project":proj,"workstream":n,"checkpoint_path":ck,"scope":scope,"summary":"workstream created; nothing built"}
open(os.path.expanduser(log),"a").write(json.dumps(e,ensure_ascii=False)+"\n")
PY
fi
