---
name: checkpoint
description: Save a lightweight internOS progress checkpoint before clearing or compacting a Codex session, when explicitly requested.
---

# Checkpoint

Identify the exact project and workstream from the current directory or the user's explicit path. Save a concise, dated checkpoint in the project's existing checkpoint location, covering current state, decisions, changed files, verification, blockers and a concrete next step. Update the active workstream's `STATUS.md` in place if applicable. Do not invent a workstream or rely on Claude hooks. Report the checkpoint path. Respect existing project conventions and permissions.
