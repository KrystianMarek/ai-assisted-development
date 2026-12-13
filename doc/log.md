# Wiki Log

Append-only chronological record of wiki activity. **Newest entries at the top.**

Each entry starts with a consistent prefix so the log is greppable:

```
## [YYYY-MM-DD] <type> | <title>
```

Types: `ingest` (new source integrated), `decision` (an ADR or choice landed),
`progress` (work status changed), `lint` (health-check pass).

Quick timeline: `grep "^## \[" doc/log.md | head -10`

---

## [2026-12-14] progress | Harden external/ scaffold, sync docs, and verify bare-remote pushes

Resolved the `external/` scaffold audit findings tracked in `aia-harness-extaudit`: moved `external/readme.md` out of `template-manifest.txt` into a protected placeholder helper in `adopt.sh` so `--force` never clobbers adopter indexes; corrected manifest-pair wording in `external/readme.md`; added inbound links from `doc/index.md`, `doc/sources/README.md`, `doc/runbooks/wiki-lint.md`, `AGENTS.md`, `README.md`, and `doc/development/adopting-with-script.md`; documented raw-artifact vs. committed-summary benchmark conventions in `doc/benchmarks/README.md`; and expanded `test/smoke-adopt.sh` with `external/` ignore/force checks plus real local bare-remote `git push` and `bd dolt push` verification.

## [2026-12-07] lint | Template hygiene and relative-path audit

Overall: 🟢 Green
- Hygiene: Removed out-of-scope inbox note (`x-research`) and archived completed `adopt.sh` feedback inbox capture; cleaned `doc/inbox/README.md`, `doc/goals.md`, `doc/status.md`, and `doc/plans/README.md`.
- Paths: Eliminated all absolute paths across tracked files (machine paths and CLI placeholders converted to repo-root-relative or relative placeholders); fixed broken `../doc/log.md` command in `doc/runbooks/wiki-lint.md`.
- Drift: Synced `README.md` with `adopt.sh` (`--ref`, `--render-only`, `--diff`, `template-manifest.txt`, `scaffold/`), fixed `AGENTS.md` timeline command (`tail` → `head`), fixed `doc/runbooks/README.md` naming example, and indexed [2026-04-20-adopt-sh-feedback.md](plans/2026-04-20-adopt-sh-feedback.md).

## [2026-12-07] lint | Wiki health check

Overall: 🟢 Green
- Freshness: Updated `doc/status.md` (was `2026-07-10`) to reflect allowlist base export (`5819e3c`) and Dolt migration (`1.0.4 → 1.3.4`).
- Contradictions: Moved completed `ai-assisted-development-llmwiki` and first `wiki-lint` goals in `doc/goals.md` to Achieved; updated `2026-07-10-llm-wiki-migration.md` in `doc/plans/README.md` from `Planning` to `Complete`.
- Orphans: 0 broken links and 0 orphan pages under `doc/`.
- Coverage gaps: `Planning` doc [2026-09-28-log-external-hygiene.md](plans/2026-09-28-log-external-hygiene.md).
- Index/log integrity: All `doc/log.md` headings conform to `## [YYYY-MM-DD] <type> | <title>`; all `doc/` categories and leaves reachable from `doc/index.md`.
- Ticket/wiki consistency: `bd` Dolt schema migrated `1.0.4 → 1.3.4` and pushed; 20/21 closed, 1 epic (`ai-assisted-development-adopt`) remains `in_progress` (no open children; plan parked).
Next steps: 1) Confirm whether to close parked epic `ai-assisted-development-adopt`.

## [2026-12-07] progress | Allowlist base export and read-only render/diff in adopt.sh

Switched `adopt.sh` from a blocklist (`TEMPLATE_EXCLUDE_PATHS`) to an explicit `template-manifest.txt` allowlist, added clean downstream index scaffolds under `scaffold/doc/{plans,development,inbox}/README.md` (zero broken links in adopted repos), and separated read-only `--render-only`, `--diff`, `--ref`, and `--dry-run` from `.git`/`pre-commit`/`bd` provisioning. Plan: [2026-12-07-allowlist-base-export.md](plans/2026-12-07-allowlist-base-export.md).

## [2026-07-10] progress | LLM Wiki migration complete

Epic `ai-assisted-development-llmwiki` closed (11/11 tickets). `doc/` is now a
development-focused LLM Wiki: `AGENTS.md` carries the wiki schema and
ingest/query/lint operations; core pages (`overview`, `index`, `log`, `goals`,
`status`) and new subdirs (`sources/`, `considerations/`) exist; a
[wiki-lint](runbooks/wiki-lint.md) runbook is in place; existing READMEs
cross-link to the wiki hub (orphan sweep clean); README documents the model.
Baseline before this work is tagged `v0.0.1`.

## [2026-07-10] progress | LLM Wiki migration underway

Migrating `doc/` into a development-focused LLM Wiki (Karpathy pattern). Added
the wiki schema to `AGENTS.md`, created `index.md` and `log.md`, and began
building the core pages. Tracked under `bd` epic
`ai-assisted-development-llmwiki`. Plan:
[plans/2026-07-10-llm-wiki-migration.md](plans/2026-07-10-llm-wiki-migration.md).
