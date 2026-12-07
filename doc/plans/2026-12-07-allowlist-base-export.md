# Plan: Allowlist Base Export & Read-Only Render/Diff in `adopt.sh`

## Objective

Harden `ai-assisted-development` as a clean, language-agnostic governance & LLM Wiki base template that both direct adopters and downstream release-time composers (such as `ai-assisted-engineering`) can consume without template-internal leaks or broken links.

## Scope

Included:

- Replace `TEMPLATE_EXCLUDE_PATHS` blocklist in `adopt.sh` with an explicit `template-manifest.txt` allowlist.
- Ship clean index scaffolds under `scaffold/doc/{plans,development,inbox}/README.md` so adopted repositories never inherit dead links to this template's own plans, guides, or inbox items.
- Separate read-only rendering and diffing from `.git`/`bd`/`pre-commit` provisioning:
  - `--render-only`: render the allowlisted base export + clean scaffolds + placeholders without touching `.git`, `pre-commit`, or `bd`.
  - `--diff`: read-only comparison of the rendered base export against `--target`.
  - `--ref REF`: export from a specific pinned git commit/tag (default: `HEAD`).
  - `--dry-run`: skip `.git/hooks` write probe so dry runs are strictly read-only.
- Expand `test/smoke-adopt.sh` to verify zero leaked template-internal files, zero broken relative Markdown links in rendered output, `--render-only`, `--diff`, and read-only `--dry-run`.
- Update `doc/development/adopting-with-script.md`, `doc/plans/README.md`, and `doc/log.md`.

Excluded:

- Engineering toolchains, build systems, or language templates (those live in `internal/ai-assisted-engineering`).
- Touching untracked/in-progress inbox files.

## Tasks

- [x] Create `template-manifest.txt` and `scaffold/doc/{plans,development,inbox}/README.md`
- [x] Refactor `adopt.sh` to use `template-manifest.txt`, `scaffold/`, `--ref`, `--render-only`, `--diff`, and read-only `--dry-run`
- [x] Expand `test/smoke-adopt.sh` with allowlist, broken-link, `--render-only`, `--diff`, and read-only `--dry-run` assertions
- [x] Update `doc/development/adopting-with-script.md`, `doc/plans/README.md`, and `doc/log.md`
- [x] Run `test/smoke-adopt.sh` and `pre-commit` checks, commit, and push

## Milestones

Single focused release on `main` so `internal/ai-assisted-engineering` can pin the resulting commit SHA.

## Dependencies

None.

## Success Criteria

- `./test/smoke-adopt.sh` passes 100% (GNU + BSD tar paths, zero broken Markdown links, zero leaked template plans/guides/inbox).
- `pre-commit` (`shellcheck`, `markdownlint`, whitespace/EOF checks) passes on all touched files.
- `adopt.sh --render-only` works in a plain non-git directory without `bd`, `dolt`, or `pre-commit`.
