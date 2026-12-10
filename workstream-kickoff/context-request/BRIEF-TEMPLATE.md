---
kind: context-brief
schema: 1
scope: workstream            # project | workstream | task
subject: <name or one-line description>
suggested_name: <kebab-case-name>
project: <project name or UNKNOWN>
parent: <parent workstream/project, or none>
generated_by: <knowledge agent name>
generated_at: <YYYY-MM-DD>
requested_by: <requester, or UNKNOWN>
confidence: medium           # high | medium | low, one line why in Gaps
---

# Context brief: <subject>

## Objective

What done looks like, and why now. [verified|recalled]

## Why (the evidence)

Numbers, incidents, user requests, each with its source.

## In scope

- Item (source)

## Out of scope

- Item, and who or what owns it instead (source)

## Locked decisions

1. Decision. Decider, date, source. Quoted when short.

## Open questions

1. Question. Recommended default: <default>, because <reason>.

## Constraints and rules

Data rules (personal or health data, secrets), branch and approval rules, budgets, deadlines, hazards.

## Code and artifact map

Repos, branches, entry points, files, services, dashboards. For code: verified on <branch> <sha>, <date>, or marked [recalled].

## People

Owner, decider, reviewers, stakeholders: names exactly as in the sources, with their role.

## Prior work

Related or archived workstreams, earlier attempts, what happened to them.

## Suggested first step

One small, concrete step.

## Requester questions

Each question asked, with its answer or UNKNOWN.

## Gaps

What you looked for and did not find, sources you could not reach, and why confidence is what it is.

## Sources

- Path, URL or identifier: what it contributed.
