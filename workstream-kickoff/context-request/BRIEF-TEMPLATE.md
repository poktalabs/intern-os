---
kind: context-brief
schema: 1
scope: workstream            # project | workstream | task
subject: "<name or one-line description>"
suggested_name: "<kebab-case-name>"
project: "<project name or UNKNOWN>"
parent: "<parent workstream or project, or none>"
generated_by: "<knowledge agent name>"
generated_at: "<YYYY-MM-DD>"
requested_by: "<requester, or UNKNOWN>"
delivery: reply              # reply | branch | comment | task
confidence: medium           # high | medium | low; one line why in Gaps
---

# Context brief: <subject>

Every factual line carries `[verified]`, `[recalled]` or `UNKNOWN`, plus its source.

## Objective

What done looks like, and why now. [verified] (source)

## Why (the evidence)

- 42 failed requests in the last week [verified] (dashboard URL)

## In scope

- Item [recalled] (source)

## Out of scope

- Item, and who or what owns it instead [verified] (source)

## Locked decisions

1. Decision. Decider, date [verified] (source). Quoted when short.

## Open questions

1. Question. Recommended default: <default>, because <reason>.

## Constraints and rules

- Data rules (personal or health data, secrets), branch and approval rules, budgets, deadlines, hazards [verified] (source)

## Code and artifact map

- Repo, branch, entry point, service or dashboard: what it is [verified] (revision <sha>, <date>) or [recalled] (source)

## People

- Name exactly as in the sources: role [verified] (source)

## Prior work

- Related or archived effort: what happened to it [recalled] (source)

## Suggested first step

One small, concrete step.

## Requester questions

1. Question as asked: answer [verified] (source), or UNKNOWN

## Gaps

What you looked for and did not find, sources you could not reach, and why confidence is what it is.

## Sources

- Path, URL or identifier: what it contributed.
