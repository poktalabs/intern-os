---
name: workstream-kickoff
description: Create a new internOS workstream ready for a fresh session to start cold, BRIEF, STATUS, DECISIONS, SESSIONS, a kickoff handoff checkpoint with a verified code map and the PROJECT.md index row, optionally from a context brief written by another agent. Use when the user says "create a workstream", "open a workstream for X", "spin this out into its own workstream", "set up a kickoff handoff", "kickoff from context brief", or asks for a workstream "ready to start on a new session".
---

# Workstream kickoff

Goal: a new session opened in `projects/<project>/workstreams/<name>/` reads one checkpoint and starts working without asking what the workstream is for.

The companion skill [`context-request/`](context-request/SKILL.md) runs on the agent that holds the context (the **Knowledge Agent**) and writes the context brief this skill consumes, for agent-to-agent kickoffs.

## Steps

0. **If given a context brief** (a file with `kind: context-brief` frontmatter, written by `context-request`): fetch it from where it was delivered (a branch: `git fetch origin <branch>` then `git show origin/<branch>:<path>`; a GitHub comment: `gh api` on the comment URL; a task comment: the board's tool; or a local path), read it first and treat it as the primary source. Use `suggested_name` as the default name, copy its locked decisions into DECISIONS.md with their sources, its open questions into the checkpoint's open decisions, and its code map into the checkpoint's code map after re-verifying every `[recalled]` entry yourself. Save the original as `workstreams/<name>/docs/context-brief.md` and link it from BRIEF.md. Its `UNKNOWN` items become questions for the owner, never guesses.

1. **Check it does not exist yet.** Look in `workstreams/` and `workstreams/archived/`, the project's `PROJECT.md` index, and the source decision (usually a `DECISIONS.md` entry in the workstream it spins out of). If the work was already decided, quote that decision; do not re-decide it.

2. **File the tracking issue first**, only with the owner's explicit go (issues are outward-facing). Body: why (with evidence), goal, first-slice scope, later slices, a "done when" checklist, and the workstream name. Every later file links it.

3. **Scaffold** with this skill's script:
   ```bash
   bash <this-skill-dir>/scripts/scaffold.sh <project-dir> <name> "<one-line scope>"
   ```
   Creates `BRIEF.md` (with `thread_id`), `STATUS.md` (pointer to the checkpoint), `DECISIONS.md`, `SESSIONS.md`, `docs/` and a checkpoint stub `docs/checkpoints/<date>-<name>-kickoff.md`. Refuses to overwrite. Set `INTERNOS_OWNER` (default: git `user.name`), `INTERNOS_HARNESS` (the `thread_id` prefix, default `claude-code`) and optionally `INTERNOS_CHECKPOINT_LOG` (a JSONL file that logs the kickoff).

4. **Fill BRIEF.md:** objective (what done looks like and why now), in scope (link the issue), out of scope (name the neighbouring workstreams that own the rest), rules (data rules such as personal or health data, branch and approval rules, project hazards). Add a `worktrees:` key only when a worktree exists.

5. **Fill DECISIONS.md:** copy the inherited decisions with their source path and date, then the decision that opened this workstream (who, why).

6. **Write the kickoff checkpoint**, the core of the handoff. Every section is required:
   - **Goal** and **Why (the evidence)**: numbers and file paths.
   - **Locked decisions**: numbered, "do NOT re-litigate".
   - **Code map**: verified against the deployed branch with the commit SHA and date (`git grep` on `origin/main`, not a stale local checkout). Entry points, call sites, what already exists, hazards (shared databases, per-deployment logs).
   - **Open decisions**: questions only the owner can answer, each with a recommended default.
   - **Build order**: numbered, first step small.
   - **Reference files**, **Critical don't-forgets**, **Pickup line** (a one-line prompt in a `text` block).

7. **Index it:** add one line under "Active workstreams" in `PROJECT.md`; if the source workstream's one-liner claimed this scope, narrow it there.

8. **Verify a cold start works:** from `projects/<project>/workstreams/<name>`, your harness's thread resolver must print this workstream (Claude Code: `adapters/claude-code/scripts/resolve-thread.sh`; Devin: `adapters/devin/scripts/resolve-workstream.sh`), and the latest-status loader, where your harness has one, must show the kickoff checkpoint. Grep every new file for the em-dash character (must be zero).

9. **If the workstream comes with a spec or plan for review,** publish it where the project's `PROJECT.md` `docs_server:` says, and give the owner its URL.

## Rules

- Add tasks with `tick add`, or write files with the scaffold.
- STATUS.md stays short (current state and next steps only); history goes to SESSIONS.md and DECISIONS.md.
- Prose in `.md` files is one line per paragraph (no hard wraps).
- The checkpoint states facts at their evidence weight; anything not verified is marked as such.
- Commit, push and open PRs only when the owner asks.
