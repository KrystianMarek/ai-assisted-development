# Finding: Live instance of the template — x-research feed wiki

## Source

x-research (`/Users/krystian/Development/x-research`), Grok Build, 2026-08-28.

## Priority

Medium — dogfood for the LLM-wiki template.

## Status

Pending triage.

## Summary

A new repo `x-research` was instantiated from the Karpathy LLM-wiki pattern (not `adopt.sh` of this template). Schema is `AGENTS.md`; compiled wiki under `wiki/`; immutable captures under `raw/`; **zk** as the CLI (no Obsidian). X bookmarks are the default ingest queue (unbookmark after compile). Cross-project routing now uses **this template's `doc/inbox/`** in sibling repos.

That is a second wiki shape next to per-project `doc/`: a **feed wiki** that fans findings into project inboxes.

## Pointers

- `/Users/krystian/Development/x-research/AGENTS.md`
- `wiki/synthesis/development-repos-vs-bookmarks.md`
- Grok Bot "one-person company" article captured at `raw/web/x-article-2089995692874068433-*.md`
- Diamandis/Ismail org-singularity: `wiki/concepts/organizational-singularity.md`

## Suggested triage

- [ ] Decide whether `adopt.sh` should mention a sibling "feed wiki" + inbox-fanout convention
- [ ] zk vs remaining Obsidian mentions in this template's docs
- [ ] Inbox naming `YYYY-MM-DD-x-research-<topic>.md` as the cross-repo standard (used this batch)

## Dependencies

None. Does not change adopt.sh until you say so.
