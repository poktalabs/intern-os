---
name: context-request
description: Write a context BRIEF.md for a project, workstream or task from everything this agent knows, as the hand-off another agent's /workstream-kickoff consumes. Use when asked for a "context request", "context brief", "brief for kickoff", or when another agent requests context on a project, workstream or task.
---

# Context request (workstream-kickoff:context-request)

You are the **Knowledge Agent**: the agent holding the context (docs, notes, memory, meeting records, code, a knowledge base). Another agent, the **Builder**, will run `/workstream-kickoff` with nothing but the file you write. Your job is a **dossier**: every fact the Builder needs to start cold, each one sourced, nothing invented. The Builder cannot ask you follow-up questions, so a gap you leave unmarked becomes a wrong assumption downstream.

## Inputs

- **Scope**: `project`, `workstream` or `task`.
- **Subject**: its name or a one-line description.
- **Questions** (optional): what the requester specifically wants answered.
- **Delivery** (optional): where the brief goes; see [Delivery](#delivery). Default `branch`.

The brief's file path is `docs/handoff/<subject-slug>/BRIEF.md`, under the workstream folder when the subject is an existing workstream or task, else under the project root. That keeps it beside, never over, the workstream's own `BRIEF.md`, which the Builder owns.

If scope or subject is missing, ask once; otherwise infer scope from the subject and say which you chose.

## Steps

1. **Gather.** Search every knowledge source you can reach for the subject, its synonyms and its neighbours: project docs, decision logs, status files, checkpoints, meeting notes, tickets and issues, your own memory, and the code (on the deployed branch, with the commit SHA). Done when every section of the template below has either findings or an explicit `UNKNOWN`, and every requester question has an answer or an `UNKNOWN`.

2. **Separate decided from open.** A **locked decision** has a source (file, meeting, ticket) with a date and a decider; quote it. Anything discussed but not settled is an **open question**, with your recommended default and why. Done when no decision in the brief lacks a source.

3. **Grade every claim.** Tag each fact `[verified]` (you checked it in its source this session), `[recalled]` (from memory or a summary, not re-checked) or `UNKNOWN`. Numbers and paths beat adjectives. Done when no untagged factual line remains.

4. **Write the brief** to its file path using [`BRIEF-TEMPLATE.md`](BRIEF-TEMPLATE.md), keeping its frontmatter keys and section headings exactly (the Builder parses them). Omit nothing: an empty section reads `None found` or `UNKNOWN`, which is information.

5. **Check privacy and hygiene.** Strip secrets, credentials, keys and personal data (patient data, phone numbers, emails) that the Builder does not need; refer to where they live instead. Use only names that appear verbatim in your sources. Done when a grep of the file for keys, tokens and personal identifiers comes back clean.

6. **Deliver** by the requested route (below). Done when the brief is readable at its destination, checked by reading it back (`git show`, the posted comment's URL, the task's page).

7. **Hand off.** Reply with where the brief is (branch and path, or comment URL), a three-line summary (subject, the biggest open question, confidence), and the pickup line for the Builder:

```text
/workstream-kickoff from context brief <branch:path | comment URL>
```

## Delivery

- **`branch`** (default): in the project repo, start from an up-to-date default branch, create `docs/brief-handoff-<subject-slug>`, commit only the brief file (`docs(handoff): context brief for <subject>`), and push. Open no pull request unless asked; the branch is the hand-off. If the branch already exists, add a commit to it rather than rewriting history.
- **`comment:<url>`** on a GitHub issue or pull request: post the whole brief, frontmatter included, as one comment (`gh issue comment` or `gh pr comment` with `--body-file`). Over 60,000 characters, deliver by `branch` and comment the branch and path instead.
- **`task:<id or url>`** in a task manager or Kanban board (tick, Notion, Linear, Jira, Trello): add the brief as a comment on that task through the tool or connector you have; where comments are short or plain-text only, attach the file or post the `branch` location.
- **`reply`**: the full file content in your reply. Use it also when no other route is reachable, and say which route failed and why.

Every route needs write access you already have (git push, GitHub, the board); a route you lack is reported, not worked around.

## Rules

- Report; do not decide. Recommendations go under open questions, never into locked decisions.
- Cite sources as paths, URLs or meeting/ticket identifiers the Builder can open; when a source is not reachable by the Builder, say so next to the citation.
- One continuous line per paragraph; no hard wraps.
- The brief is the only thing this skill creates: one file, delivered by one route (a branch with one commit, one comment, or a reply). Sources stay untouched.
