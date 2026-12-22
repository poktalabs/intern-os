#!/usr/bin/env bash
#
# latest.sh: gather the latest state of an internOS workspace, project or
# workstream, so any agent (Claude Code on the laptop, Duki on Render, Codex)
# can pick up the work cold. Read-only: it never pulls, fetches or edits.
#
# Usage:
#   latest.sh [--for <agent>] [<scope>]
#
# <scope> is one of:
#   (nothing)                          the current directory
#   /abs/or/relative/path              a directory inside a workspace
#   <workspace>[/<project>[/<workstream>]]   e.g. myworkspace/acme/growth
#   <project> or <project>/<workstream> or <workstream>   exact name, searched across
#                                      workspaces; ambiguous names list the matches and exit 2
#
# --for <agent>  lists only HANDOFFs addressed to <agent> (or to "any").
#
# Env:
#   INTERNOS_ROOT            workspaces root (default: /opt/data/workspaces if it
#                            exists, else ~/workspaces)
#   INTERNOS_CHECKPOINT_LOG  optional checkpoint log (default ~/.claude/checkpoint-log.jsonl;
#                            missing on Duki, which is fine)
#
# Exit: 0 ok, 1 not inside a workspace, 2 ambiguous or unknown scope.

set -uo pipefail

FOR=""
ARG=""
while [[ $# -gt 0 ]]; do
    case "$1" in
        --for) FOR="${2:-}"; shift 2 ;;
        -h|--help) sed -n '2,27p' "$0"; exit 0 ;;
        *) ARG="$1"; shift ;;
    esac
done

if [[ -n "${INTERNOS_ROOT:-}" ]]; then ROOT="$INTERNOS_ROOT"
elif [[ -d /opt/data/workspaces ]]; then ROOT=/opt/data/workspaces
else ROOT="$HOME/workspaces"; fi
ROOT="$(cd "$ROOT" 2>/dev/null && pwd -P)" || ROOT=""
LOG="${INTERNOS_CHECKPOINT_LOG:-$HOME/.claude/checkpoint-log.jsonl}"

# --- helpers ----------------------------------------------------------------

field() { grep -m1 -iE "^\**$2\**:" "$1" 2>/dev/null | sed -E "s/^\**[^:]*:\**[[:space:]]*//"; }

fm_field() {  # YAML frontmatter value of key $2 in file $1
    awk -v k="$2" 'NR==1 && $0!="---"{exit} NR>1 && $0=="---"{exit}
        NR>1 { if (index($0, k":")==1) { sub("^" k ":[[:space:]]*", ""); sub("[[:space:]]+#.*$", ""); print; exit } }' "$1"
}

mtime() { stat -f %m "$1" 2>/dev/null || stat -c %Y "$1"; }
day_of() { local t; t="$(mtime "$1")"; date -r "$t" +%Y-%m-%d 2>/dev/null || date -d "@$t" +%Y-%m-%d; }

is_workspace() { [[ -d "$1/projects" && ! -f "$1/PROJECT.md" ]] && compgen -G "$1/projects/*/PROJECT.md" >/dev/null; }
is_project()   { [[ -f "$1/PROJECT.md" && "$1" == */projects/* ]]; }
is_workstream(){ [[ "$(basename "$(dirname "$1")")" == workstreams && -f "$1/BRIEF.md" ]] && is_project "$(dirname "$(dirname "$1")")"; }

up_to() {  # nearest ancestor (or self) passing predicate $1
    local pred="$1" d="$2"
    while [[ -n "$d" && "$d" != "/" ]]; do
        "$pred" "$d" && { echo "$d"; return 0; }
        d="$(dirname "$d")"
    done
    return 1
}

# Resolve a scope argument to an absolute directory.
resolve_scope() {
    local a="$1" ws p w
    if [[ -d "$a" ]]; then (cd "$a" && pwd -P); return 0; fi
    [[ -n "$ROOT" ]] || { echo "latest: no workspaces root found" >&2; return 2; }
    [[ -d "$ROOT/$a" ]] && { (cd "$ROOT/$a" && pwd -P); return 0; }
    IFS=/ read -r ws p w <<< "$a"
    if [[ -n "$p" && -d "$ROOT/$ws/projects" ]]; then
        local d="$ROOT/$ws/projects/$p"
        [[ -n "$w" ]] && d="$d/workstreams/$w"
        [[ -d "$d" ]] && { (cd "$d" && pwd -P); return 0; }
        echo "latest: no such scope: $a (looked for $d)" >&2; return 2
    fi
    # Exact-name search: <project>/<workstream>, <project> or <workstream>.
    local matches
    if [[ "$a" == */* ]]; then
        matches="$(ls -d "$ROOT"/*/projects/"${a%%/*}"/workstreams/"${a#*/}" 2>/dev/null)"
    else
        matches="$( { ls -d "$ROOT"/*/projects/"$a" 2>/dev/null; ls -d "$ROOT"/*/projects/*/workstreams/"$a" 2>/dev/null; } )"
    fi
    local n; n="$(printf '%s' "$matches" | grep -c . || true)"
    if [[ "$n" -eq 1 ]]; then (cd "$matches" && pwd -P); return 0; fi
    if [[ "$n" -eq 0 ]]; then echo "latest: no workspace, project or workstream named '$a' under $ROOT" >&2; return 2; fi
    echo "latest: '$a' is ambiguous; pass one of these:" >&2
    printf '%s\n' "$matches" | sed "s#^$ROOT/##; s#/projects/#/#; s#/workstreams/#/#; s#^#  #" >&2
    return 2
}

# Freshness of the git repo holding $1: last fetch, ahead/behind, dirty files.
freshness() {
    local top up ahead behind fetched dirty
    top="$(git -C "$1" rev-parse --show-toplevel 2>/dev/null)" || { echo "repo: none (this scope is not in git; other machines cannot see it)"; return; }
    up="$(git -C "$top" rev-parse --abbrev-ref '@{u}' 2>/dev/null)"
    if [[ -z "$up" ]]; then
        echo "repo: ${top#"$ROOT"/} (no upstream; nothing here reaches other machines)"
    else
        read -r ahead behind < <(git -C "$top" rev-list --left-right --count HEAD...@{u} 2>/dev/null | tr '\t' ' ')
        fetched="never"
        [[ -f "$top/.git/FETCH_HEAD" ]] && fetched="$(date -r "$(mtime "$top/.git/FETCH_HEAD")" '+%Y-%m-%d %H:%M' 2>/dev/null || date -d "@$(mtime "$top/.git/FETCH_HEAD")" '+%Y-%m-%d %H:%M')"
        echo "repo: ${top#"$ROOT"/} -> $up, last fetch $fetched, ahead ${ahead:-?}, behind ${behind:-?}"
    fi
    dirty="$(git -C "$1" status --short -- . 2>/dev/null | wc -l | tr -d ' ')"
    [[ "$dirty" -gt 0 ]] && echo "  $dirty uncommitted change(s) under this scope"
    return 0
}

recent_commits() {
    git -C "$1" rev-parse --is-inside-work-tree >/dev/null 2>&1 || { echo "(not a git repo)"; return; }
    git -C "$1" log -n "$2" --date=short --format='%ad %h %an: %s' -- . 2>/dev/null
}

# Newest log entry whose checkpoint file exists and lives inside $1. Matching on
# the checkpoint's own path (not the session cwd) keeps a session that worked on
# another project from leaking its checkpoint into this scope.
# An optional second argument (a workstream name) keeps only entries logged for
# that workstream, so sibling workstreams in one project do not show each
# other's checkpoints (all of them live in the project's docs/checkpoints/).
logged_checkpoint() {
    [[ -r "$LOG" ]] && command -v jq >/dev/null 2>&1 || return 0
    tail -n 400 "$LOG" | jq -r --arg s "$1/" --arg w "${2:-}" 'select(type=="object")
        | select((.checkpoint_path // "") | startswith($s))
        | select($w == "" or (.workstream // "") == $w)
        | "\(.ts)\t\(.checkpoint_path)\t\(.summary // "")"' 2>/dev/null \
      | while IFS=$'\t' read -r ts p s; do [[ -f "$p" ]] && printf '%s\t%s\t%s\n' "$ts" "$p" "$s"; done | tail -1
}

status_pointer() {
    local f="$1" rel
    [[ -f "$f" ]] || return 0
    rel=$(grep -m1 -i 'pick-up checkpoint' "$f" | sed -E 's/.*\*\*[[:space:]]*//; s/[[:space:]]*[:(].*$//; s/`//g')
    [[ -n "$rel" ]] || return 0
    (cd "$(dirname "$f")" && [[ -f "$rel" ]] && echo "$(cd "$(dirname "$rel")" && pwd -P)/$(basename "$rel")")
}

newest_checkpoint() { ls -t "$1"/docs/checkpoints/*.md 2>/dev/null | head -1; }

# HANDOFF files under the given dirs (searched to the workstream level).
handoffs() {
    local f st to rel any=0
    while IFS= read -r f; do
        [[ -f "$f" ]] || continue
        st="$(fm_field "$f" status)"; to="$(fm_field "$f" to)"
        case "$st" in done|cancelled) continue ;; esac
        if [[ -n "$FOR" && "$to" != "$FOR" && "$to" != any ]]; then continue; fi
        rel="${f#"$ROOT"/}"
        printf -- '- [%s] to %s from %s%s: %s\n' "${st:-?}" "${to:-?}" "$(fm_field "$f" from)" \
            "$( c="$(fm_field "$f" claimed_by)"; [[ -n "$c" ]] && echo ", claimed by $c" )" "$rel"
        any=1
    done < <(for d in "$@"; do
                 ls "$d"/handoffs/HANDOFF-*.md "$d"/workstreams/*/handoffs/HANDOFF-*.md \
                    "$d"/projects/*/handoffs/HANDOFF-*.md "$d"/projects/*/workstreams/*/handoffs/HANDOFF-*.md 2>/dev/null
             done | sort -u)
    [[ "$any" -eq 1 ]] || echo "(none open${FOR:+ for $FOR})"
}

notion_tasks() {
    local hub tasks
    hub="$(field "$1/PROJECT.md" notion_hub)"
    [[ -n "$hub" ]] || return 0
    tasks="$(printf '%s' "$hub" | grep -oE 'Tasks collection://[0-9a-f-]+' | head -1 | sed 's/^Tasks //')"
    echo
    echo "== Notion task board (board of record; query it if you have Notion access) =="
    echo "NOTION_HUB: $hub"
    [[ -n "$tasks" ]] && echo "NOTION_TASKS: $tasks"
}

tick_tasks() {
    command -v tick >/dev/null 2>&1 || return 0
    local out; out=$(cd "$1" && tick list ${2:+--tag "$2"} 2>/dev/null | head -20)
    echo; echo "== Open tick tasks${2:+ (tag: $2)} =="; echo "${out:-(none)}"
}

# Most recent STATUS `updated:` date of a workstream (falls back to file mtime).
ws_updated() {
    local s="$1/STATUS.md" k
    k="$(field "$s" updated | grep -oE '[0-9]{4}-[0-9]{2}-[0-9]{2}' | head -1)"
    [[ -z "$k" && -f "$s" ]] && k="$(day_of "$s")"
    echo "${k:-0000-00-00}"
}

# --- resolve ------------------------------------------------------------------

if [[ -n "$ARG" ]]; then
    START="$(resolve_scope "$ARG")" || exit 2
else
    START="$(pwd -P)"
    # On the laptop, a code worktree binds to its workstream through resolve-thread.sh.
    for c in "$HOME/.claude/skills/intern-os/scripts/resolve-thread.sh"; do
        if [[ -x "$c" ]]; then
            r="$(INTERNOS_WORKSPACE="${INTERNOS_WORKSPACE:-$ROOT}" "$c" 2>/dev/null)" && [[ -n "$r" ]] && START="$r"
        fi
    done
fi

if   ws_dir="$(up_to is_workstream "$START")"; then MODE=workstream
elif pr_dir="$(up_to is_project "$START")";    then MODE=project
elif wk_dir="$(up_to is_workspace "$START")";  then MODE=workspace
else
    echo "latest: $START is not inside an internOS workspace, project or workstream."
    exit 1
fi

# --- workstream ---------------------------------------------------------------

if [[ "$MODE" == workstream ]]; then
    project_root="$(dirname "$(dirname "$ws_dir")")"
    ws="$(basename "$ws_dir")"
    rel_proj="${project_root#*/projects/}"
    tid="$(field "$ws_dir/BRIEF.md" thread_id)"
    echo "MODE: workstream"
    echo "WORKSTREAM: $ws"
    echo "PROJECT: $(basename "$project_root")"
    echo "PATH: ${ws_dir#"$ROOT"/}"
    echo "THREAD_ID: ${tid:-(missing)}"
    if [[ "$tid" != *":projects/$rel_proj/workstreams/$ws" ]]; then
        echo "WARNING: BRIEF thread_id does not match this path (expected ...:projects/$rel_proj/workstreams/$ws). Stop and tell the owner."
    fi
    echo "BRIEF status: $(field "$ws_dir/BRIEF.md" status)"
    echo "$(freshness "$ws_dir")"

    echo; echo "== Open HANDOFFs =="
    handoffs "$ws_dir"

    echo; echo "== CHECKPOINT =="
    pointer="$(status_pointer "$ws_dir/STATUS.md")"
    logged="$(logged_checkpoint "$project_root" "$ws")"
    if [[ -n "$logged" ]]; then IFS=$'\t' read -r ts p s <<< "$logged"; echo "logged: ${p#"$ROOT"/} ($ts)"; echo "  $s"; fi
    [[ -n "$pointer" ]] && echo "STATUS pointer: ${pointer#"$ROOT"/}"
    if [[ -z "$logged" && -z "$pointer" ]]; then
        n="$(newest_checkpoint "$project_root")"
        if [[ -n "$n" ]]; then echo "newest project checkpoint (may belong to another workstream): ${n#"$ROOT"/}"; else echo "(none found)"; fi
    fi

    echo; echo "== STATUS.md =="
    cat "$ws_dir/STATUS.md" 2>/dev/null || echo "(missing)"

    echo; echo "== Last 5 sessions =="
    grep -E '^[0-9]{4}-' "$ws_dir/SESSIONS.md" 2>/dev/null | tail -5 || echo "(none)"

    echo; echo "== Recent commits touching this workstream =="
    recent_commits "$ws_dir" 5

    tick_tasks "$ws_dir" "$ws"
    notion_tasks "$project_root"
    exit 0
fi

# --- project ------------------------------------------------------------------

if [[ "$MODE" == project ]]; then
    echo "MODE: project"
    echo "PROJECT: $(basename "$pr_dir")"
    echo "PATH: ${pr_dir#"$ROOT"/}"
    echo "$(freshness "$pr_dir")"

    echo; echo "== Open HANDOFFs =="
    handoffs "$pr_dir"

    echo; echo "== CHECKPOINT =="
    logged="$(logged_checkpoint "$pr_dir")"
    newest="$(newest_checkpoint "$pr_dir")"
    if [[ -n "$logged" ]]; then IFS=$'\t' read -r ts p s <<< "$logged"; echo "logged: ${p#"$ROOT"/} ($ts)"; echo "  $s"; fi
    [[ -n "$newest" ]] && echo "newest in docs/checkpoints: ${newest#"$ROOT"/}"
    [[ -z "$logged" && -z "$newest" ]] && echo "(none found)"

    echo; echo "== Workstreams, most recently updated first (archived excluded) =="
    found=0
    for b in "$pr_dir"/workstreams/*/BRIEF.md; do
        [[ -f "$b" ]] || continue
        d="$(dirname "$b")"; found=1
        printf '%s\t%s\t%s\t%s\n' "$(ws_updated "$d")" "$(basename "$d")" \
            "$(field "$b" status)" "$(field "$d/STATUS.md" state | cut -c1-220)"
    done | sort -r | awk -F'\t' '{printf "- %s [%s] updated %s\n    %s\n", $2, $3, $1, $4}'
    [[ -d "$pr_dir/workstreams" ]] || echo "(no workstreams/ dir)"

    echo; echo "== Recent commits in the project =="
    recent_commits "$pr_dir" 8
    [[ -f "$pr_dir/TICK.md" ]] && tick_tasks "$pr_dir"
    notion_tasks "$pr_dir"
    exit 0
fi

# --- workspace ----------------------------------------------------------------

echo "MODE: workspace"
echo "WORKSPACE: $(basename "$wk_dir")"
echo "PATH: ${wk_dir#"$ROOT"/}"
echo "$(freshness "$wk_dir")"

echo; echo "== Open HANDOFFs =="
handoffs "$wk_dir"

echo; echo "== Projects, most recently active first =="
for p in "$wk_dir"/projects/*/PROJECT.md; do
    [[ -f "$p" ]] || continue
    d="$(dirname "$p")"; best="0000-00-00"; bw=""
    for s in "$d"/workstreams/*/STATUS.md; do
        [[ -f "$s" ]] || continue
        u="$(ws_updated "$(dirname "$s")")"
        [[ "$u" > "$best" ]] && { best="$u"; bw="$(basename "$(dirname "$s")")"; }
    done
    [[ "$best" == 0000-00-00 ]] && best="$(day_of "$p")"
    printf '%s\t%s\t%s\n' "$best" "$(basename "$d")" "${bw:+latest workstream: $bw}"
done | sort -r | head -15 | awk -F'\t' '{printf "- %s (%s) %s\n", $2, $1, $3}'
exit 0
