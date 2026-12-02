---
name: workstream-kickoff
description: Create an internOS workstream with a cold-start handoff when the user asks to create, open, or spin out a workstream.
---

# Workstream kickoff

Create a workstream that a fresh session can pick up from its BRIEF, STATUS and checkpoint. Resolve the project and requested scope exactly; check the active and archived workstreams and project index for duplicates. Preserve inherited decisions with their source and date rather than deciding them again. Follow project-level AGENTS.md and existing workspace conventions.

Use `python3 <this-skill-directory>/scripts/scaffold.py <project-dir> <name> --owner <owner>` to create a starting set of files. The owner must come from the user or project context. The helper refuses existing destinations and does not create a platform thread binding; Codex resolves by the exact workstream path. If an established project requires a primary `thread_id`, use its actual existing communication binding or obtain the needed details; never invent one or replace another harness's binding. A scaffold contains placeholders and is not a completed handoff.

Complete the BRIEF with the objective, scope, exclusions and applicable project rules. Put inherited decisions and their evidence in DECISIONS. Write the checkpoint with the goal and evidence, locked decisions, open decisions, a small first build step, relevant paths, hazards and a pickup prompt. For code work, verify the code map and identify the exact branch and commit examined; distinguish unverified claims. Update STATUS in place and add the workstream to the project index if the project maintains one. Avoid reading unrelated workstreams unless necessary and authorized.

Create a tracking issue only when explicitly requested or otherwise authorized; link it where useful. Do not assume tick writes are unsafe everywhere: follow project guidance and use existing task workflows when applicable. Do not publish, push or commit as part of kickoff unless authorized. Verify the files, checkpoint link and exact workstream path, and report any remaining placeholders or unverified evidence. Do not rely on Claude hooks, Claude logs, or a Claude resolver for Codex discovery.
