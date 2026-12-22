#!/usr/bin/env bash
#
# sync.sh: clone or update the internOS state repos listed in repos.tsv under
# the workspaces root, as sparse checkouts holding internOS files only (no code,
# no clinical or raw material). Run before latest.sh so it reads current state.
#
# Usage: sync.sh [<scope-prefix>]
#   <scope-prefix>  only repos whose path starts with it, or that contain it
#                   (e.g. "myworkspace/projects/acme"); default: all repos.
#
# Env:
#   INTERNOS_ROOT   workspaces root (default /opt/data/workspaces if present, else ~/workspaces)
#   SYNC_HTTPS=1    rewrite git@github.com:owner/repo URLs to https (Duki uses a token over https)
#   REPOS_TSV       manifest path (default: ../repos.tsv next to this script)
#
# repos.tsv: one repo per line, "<path relative to root><TAB><git url>"; # comments allowed.
# Parents are synced before nested repos (a project repo inside a workspace repo).
# Exit: 0 all synced, 1 at least one repo failed (others still synced).

set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
TSV="${REPOS_TSV:-$HERE/../repos.tsv}"
if [[ -n "${INTERNOS_ROOT:-}" ]]; then ROOT="$INTERNOS_ROOT"
elif [[ -d /opt/data/workspaces ]]; then ROOT=/opt/data/workspaces
else ROOT="$HOME/workspaces"; fi
mkdir -p "$ROOT"
SCOPE="${1:-}"

# internOS files only. Matches both a workspace repo (projects/ inside) and a
# project repo (workstreams/ at its root).
read -r -d '' SPARSE <<'EOF'
/*.md
/docs/checkpoints/
/handoffs/
/workstreams/*/*.md
/workstreams/*/handoffs/
/projects/REGISTRY.md
/projects/*/*.md
/projects/*/handoffs/
/projects/*/docs/checkpoints/
/projects/*/workstreams/*/*.md
/projects/*/workstreams/*/handoffs/
EOF

FAIL=0
while IFS=$'\t' read -r path url; do
    [[ -z "$path" || "$path" == \#* ]] && continue
    if [[ -n "$SCOPE" && "$path" != "$SCOPE"* && "$SCOPE" != "$path"* ]]; then continue; fi
    [[ "${SYNC_HTTPS:-0}" == 1 ]] && url="$(printf '%s' "$url" | sed -E 's#^git@github\.com:#https://github.com/#')"
    dir="$ROOT/$path"
    if [[ ! -d "$dir/.git" ]]; then
        if [[ -d "$dir" && -n "$(ls -A "$dir" 2>/dev/null)" ]]; then
            echo "skip $path: directory exists and is not a git clone"; FAIL=1; continue
        fi
        mkdir -p "$dir"
        if git clone --quiet --filter=blob:none --no-checkout "$url" "$dir" \
           && printf '%s\n' "$SPARSE" | git -C "$dir" sparse-checkout set --no-cone --stdin \
           && git -C "$dir" checkout --quiet; then
            echo "cloned $path"
        else
            echo "FAILED clone $path ($url)"; FAIL=1
        fi
        continue
    fi
    printf '%s\n' "$SPARSE" | git -C "$dir" sparse-checkout set --no-cone --stdin 2>/dev/null
    if out="$(git -C "$dir" pull --quiet --rebase --autostash 2>&1)"; then
        echo "updated $path ($(git -C "$dir" log -1 --format='%h %cs'))"
    else
        echo "FAILED pull $path: $(printf '%s' "$out" | tail -2 | tr '\n' ' ')"; FAIL=1
    fi
done < <(grep -v '^[[:space:]]*$' "$TSV" | awk -F'\t' '{print length($1) "\t" $0}' | sort -n | cut -f2-)
exit $FAIL
