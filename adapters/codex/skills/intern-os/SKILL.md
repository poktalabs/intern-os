---
name: intern-os
description: Operate within an internOS workstream in Codex, including exact workstream resolution, context loading, task claims, and session handoff. Use when the user names an internOS workstream or the working directory is inside one.
---

# internOS for Codex

Resolve the workstream from the exact path supplied by the user or from the current working directory under `projects/<project>/workstreams/<name>/`. Do not infer a workstream from a similar name. When the working directory is a code worktree, use an explicit `worktrees:` declaration in the workstream BRIEF; if ownership is ambiguous, ask. If no workstream is identified, do not enter the workstream protocol.

Read the project `AGENTS.md` if present, then the workstream `BRIEF.md` and `STATUS.md`. Read other files only as needed. Preserve the existing primary `thread_id` and any other harness bindings; a Codex session ID is not a durable workstream identity. Do not claim that Claude Code hooks execute in Codex.

For an existing task, check `tick list --tag <workstream>` and claim it using an appropriately registered agent identity before working. At the session boundary, complete or release the claim as appropriate, update `STATUS.md` in place with state, next step and blockers, and preserve important decisions in their existing canonical files. Use `$session-wrap` for a requested full handoff or `$checkpoint` for a lightweight save. Follow the user's instructions and the active environment's permissions when writing files.

Use the installed framework references in `references/` for the detailed doctrine. Do not read unrelated workstreams by default.
