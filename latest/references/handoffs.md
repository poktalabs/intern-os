# HANDOFF files (peer handoff, internOS)

A HANDOFF is a message from one agent to another agent (or to whoever picks it up) asking it to take over a piece of work in an internOS workstream. It is a message type, not a per-workstream file: a workstream holds as many as it needs, one file each, so several agents can work in parallel in the same tree without touching each other's files.

This extends the internOS isolated-session handoff (v0.4.0, `handoffs/<id>.yml` plus a return `.md`). That one is for a coordinator spawning a subagent on the same machine. A HANDOFF is for a peer on another machine (Duki on Render, a laptop Claude Code session, Codex): the receiver works the workstream for the session and may update its state files. Both live in the same `handoffs/` folder; the `HANDOFF-` prefix tells them apart.

## Where and how it is named

`<workstream>/handoffs/HANDOFF-<YYYY-MM-DD-HHMM>-<to>-<slug>.md`

- `<YYYY-MM-DD-HHMM>`: creation time in Mel's timezone (America/Mexico_City). Sorting the folder sorts the messages.
- `<to>`: the receiving agent in lowercase (`duki`, `claude-code`, `codex`), or `any` when whoever picks it up first should take it.
- `<slug>`: three to six kebab-case words naming the work.

Example: `handoffs/HANDOFF-2026-12-09-1700-duki-week1-outreach.md`.

A handoff about the whole project, not one workstream, goes in `<project>/handoffs/`.

## Format

Markdown with YAML frontmatter. The frontmatter is for machines (the latest script lists it); the body is the brief.

```yaml
---
internos_handoff: peer-v1
from: claude-code            # who wrote it
to: duki                     # who it is for, or any
status: open                 # open | claimed | done | blocked | cancelled
claimed_by:                  # filled by the receiver when it claims
created: 2026-12-09T17:00-06:00
updated: 2026-12-09T17:00-06:00
project: acme
workstream: growth
path: myworkspace/projects/acme/workstreams/growth
thread_id: claude-code:projects/acme/workstreams/growth
---
```

`path` is relative to the workspaces root (`~/workspaces` on the laptop, `/opt/data/workspaces` on Duki), so the same file works on every machine. `thread_id` must equal the one in the workstream's `BRIEF.md`; the receiver checks it before doing anything.

Body sections, in this order (omit a section only when it has nothing to say):

1. `## The job`: what to do, in one paragraph, and why it matters now.
2. `## Read first`: the files to load, in order, relative to the workstream. Point at files; never paste their content (files are the source of truth).
3. `## Where it stands`: the state at the time of writing, dated. Short; STATUS.md has the rest.
4. `## You may, without asking`: what the receiver can do on its own.
5. `## Needs Mel's explicit yes`: actions that wait for Mel, every time.
6. `## Access you need`: tools, accounts and data the work requires, and what to do if one is missing.
7. `## Done when`: the observable finish line.
8. `## Stop and ask when`: the conditions that end the run early.
9. `## Result`: empty at creation. The receiver writes what it did, what changed, and what is open, then sets `status`.

## Lifecycle

1. **Write.** The sender creates the file with `status: open`, commits and pushes it. A HANDOFF that is not pushed does not exist for an agent on another machine.
2. **Claim.** The receiver pulls, checks `thread_id`, sets `status: claimed`, `claimed_by: <agent>`, `updated`, commits and pushes before doing the work. If the push is rejected, it pulls again; if the file now shows another claimer, it stops and leaves that handoff alone. That push race is the lock.
3. **Work.** The receiver works the workstream like any session: it may update `STATUS.md`, `SESSIONS.md` and `MEMORY.md`, and append to `DECISIONS.md` only for decisions Mel actually made. Commit and push state often, in small commits.
4. **Close.** The receiver fills `## Result`, sets `status: done` (or `blocked` with the reason in Result), updates `STATUS.md`, commits and pushes.

Only the sender or Mel sets `cancelled`. Never delete a HANDOFF: the folder is the audit trail.

## Rules

- No personal data in a HANDOFF: no patient data, no doctor or client names, phones or emails. Point at the system that holds them (the CRM) instead.
- No secrets, tokens or keys.
- One HANDOFF, one job. Split unrelated work into separate files so different agents can claim them.
- No em-dashes; one line per paragraph.
