# Implementation Plans & Tasks

This directory contains implementation plans, feature roadmaps, and design documents.

> **Hard rule (from CLAUDE.md):** All implementation plans MUST be saved here **before implementation begins**. Agents must save the plan file and get user approval before writing any implementation code.

## Naming Convention

- `YYYY-MM-DD-<description>.md` for dated plans
- `<topic>.md` for ongoing tracking documents

## Plans Index

| Plan | Description | Status | Date |
|------|-------------|--------|------|
| [adopt.sh](2026-04-17-adopt-script.md) | Automate template adoption | Parked | 2026-04-17 |
| [adopt.sh feedback](2026-04-20-adopt-sh-feedback.md) | Address P1–P4 adoption feedback (writability preflight, markers, exclusions, placeholder README) | Complete | 2026-04-20 |
| [LLM Wiki migration](2026-07-10-llm-wiki-migration.md) | Turn `doc/` into a development-focused LLM Wiki | Complete | 2026-07-10 |
| [Log, external/, hygiene](2026-09-28-log-external-hygiene.md) | Conflict-free one-line log, `external/` scaffold, repo hygiene duty | Planning | 2026-09-28 |
| [Allowlist base export](2026-12-07-allowlist-base-export.md) | Switch `adopt.sh` to explicit allowlist, clean scaffolds, `--render-only` and `--diff` | Complete | 2026-12-07 |

Status vocabulary: `Planning` → `Approved` → `Active` → `Complete` / `Superseded` / `Parked` / `Disabled`.

## Plan Template

```markdown
# Plan: <Title>

## Objective
What are we trying to achieve?

## Scope
What is included / excluded?

## Tasks
- [ ] Task 1
- [ ] Task 2
- [ ] Task 3

## Milestones
Target milestones (no time estimates — focus on what, not how long).

## Dependencies
Prerequisites and blockers.

## Success Criteria
How do we know this is done?
```

## Related

- Wiki hub: [Overview](../overview.md) · [Index](../index.md) · [Goals](../goals.md) · [Status](../status.md)
- [Operational Runbooks](../runbooks/README.md)
- [Inbox — Incoming Requests](../inbox/README.md)
- [Architecture Decisions](../decisions/README.md)
- [Vision & Ideas](../vision/README.md)
