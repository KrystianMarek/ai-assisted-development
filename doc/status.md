# Status

Current progress snapshot. This is the narrative complement to `bd status` —
refresh it whenever work state changes, and on every [wiki-lint](runbooks/wiki-lint.md)
pass. For the authoritative, live work queue, run `bd ready` and `bd status`.

_Last updated: 2026-12-07_

## At a glance

| Dimension | State |
|---|---|
| Release | `v0.0.1` tagged (template baseline) |
| Active epic | `ai-assisted-development-adopt` (`in_progress`; `doc/plans/2026-04-17-adopt-script.md` parked) |
| Dolt schema | `1.3.4` (migrated from `1.0.4` and pushed) |

## In progress

- `ai-assisted-development-adopt` (epic, parked plan `doc/plans/2026-04-17-adopt-script.md`; no open child tickets).

## Done recently

- **Template hygiene & relative-path audit (2026-12-07):** Removed external/completed inbox captures (`x-research` and completed `blog` feedback), replaced all hardcoded and placeholder absolute paths with repo-root-relative or relative placeholders, fixed `doc/runbooks/wiki-lint.md` (`../doc/log.md` → `doc/log.md`), and synced `README.md`, `AGENTS.md`, `doc/plans/README.md`, and `doc/runbooks/README.md`.
- **Dolt migration & first `wiki-lint` pass (2026-12-07):** Migrated `.beads` Dolt schema `1.0.4 → 1.3.4` and pushed remote; ran full [wiki-lint](runbooks/wiki-lint.md), reconciled stale goal/plan statuses, and ignored `*.gate.lock*` in `.gitignore`.
- **Allowlist base export & read-only render/diff (`5819e3c`):** Switched `adopt.sh` to explicit `template-manifest.txt` allowlist, added clean downstream index scaffolds under `scaffold/`, and added `--ref`, `--render-only`, `--diff`, and read-only `--dry-run` ([2026-12-07-allowlist-base-export.md](plans/2026-12-07-allowlist-base-export.md)).
- **LLM Wiki migration complete** (`ai-assisted-development-llmwiki`, 11/11):
  wiki schema in `AGENTS.md`; core pages `overview`/`index`/`log`/`goals`/`status`;
  new `sources/` and `considerations/`; `wiki-lint` runbook; cross-linked READMEs
  (orphan sweep clean); README refreshed.

## Blocked / waiting

- _none_

## Next up

- Decide whether to advance or park [2026-09-28-log-external-hygiene.md](plans/2026-09-28-log-external-hygiene.md) and close `ai-assisted-development-adopt`.

## How this page is maintained

Update on any status change and during lint passes. Keep it short — link to `bd`
for detail rather than duplicating ticket bodies. Reference ticket IDs so the
page stays cross-linked to the tracker.

## Related

- [goals.md](goals.md) — where we are headed
- [log.md](log.md) — chronological history
- [plans/](plans/README.md) — active plans
- [index.md](index.md) — full catalog
