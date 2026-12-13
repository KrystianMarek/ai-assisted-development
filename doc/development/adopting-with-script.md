# Adopting the Template with `adopt.sh`

`adopt.sh` is a convenience script that automates the most mechanical parts of bootstrapping a new project from the `ai-assisted-development` template, and also provides read-only rendering and diffing for downstream release-time composers (such as `ai-assisted-engineering`). It is optional — the manual [Project Initialization Checklist](../../AGENTS.md#-project-initialization-checklist--remove-this-section-after-completion) in `AGENTS.md` is always authoritative.

## What `adopt.sh` does

- **Explicit allowlist export (`template-manifest.txt`):** Copies only the exact allowlisted tracked files via `git archive <ref>` (`AGENTS.md`, `CLAUDE.md` symlink, `.pre-commit-config.yaml`, `.claude/settings.json`, `.gitignore`, `.markdownlint.yaml`, `LICENSE`, `external/.gitignore`, `doc/index.md`, `doc/runbooks/wiki-lint.md`, and generic `doc/*/README.md` files). Template-about-template plans, inbox items, guides, tests, and untracked files can never leak downstream.
- **Clean index scaffolds (`scaffold/`):** Installs clean, link-verified `README.md` index scaffolds for `doc/plans/`, `doc/development/`, and `doc/inbox/` so adopted repositories never inherit broken links to this template's own internal docs.
- **Portable tar extraction:** Probes GNU tar capabilities (`--skip-old-files`, `--anchored`, `--strip-components=1`) rather than trusting OS/vendor strings; uses the GNU fast path when supported and falls back to a staging-dir copy on BSD/libarchive/busybox.
- **Project placeholders:** Writes placeholder `README.md`, `external/readme.md`, and wiki core pages (`doc/overview.md`, `doc/goals.md`, `doc/status.md`, `doc/log.md`) only when absent; never overwrites user content even with `--force`.
- **Read-only modes (`--render-only`, `--diff`, `--dry-run`):**
  - `--render-only` renders the allowlisted base export, clean scaffolds, and placeholders into `--target DIR` without requiring `.git`, `pre-commit`, `dolt`, or `bd`. Combine with `--ref <commit>` to pin an exact base commit.
  - `--diff` compares the rendered base template against `--target DIR` and prints `ADD` / `UNCHANGED` / `MODIFIED` per file without modifying anything.
  - `--dry-run` prints planned commands without touching `.git/hooks` or the target directory.
- **Local provisioning (default mode):** Runs a `.git/hooks/` and `.git/config` writability preflight, installs `pre-commit`, runs `bd init`, ensures `BEADS-INTEGRATION` markers exist in `AGENTS.md`, merges the BEADS hook above `pre-commit`'s `exec`, and configures `git config beads.role`.

## What `adopt.sh` does **not** copy

Anything not listed in `template-manifest.txt` or `scaffold/` is excluded by default, including:

- `README.md` (placeholder written instead)
- `adopt.sh`, `template-manifest.txt`, `test/`
- `doc/development/adopting-with-script.md`
- All `doc/plans/*.md` and `doc/inbox/*.md` documents belonging to this template repository
- `external/readme.md` and `doc/{overview,goals,status,log}.md` (protected placeholders written only when absent)

## Usage

```bash
# Preview changes (read-only)
./adopt.sh --target ../your-repo --dry-run

# Compare rendered base template against an existing repo (read-only)
./adopt.sh --target ../your-repo --diff

# Render base files only (no git/pre-commit/bd; useful for release composers)
./adopt.sh --render-only --ref <commit-sha> --target ../staging

# Full adoption (files + pre-commit + bd)
./adopt.sh --target ../your-repo --role maintainer
```

## Extending the base export

Because `adopt.sh` uses an **explicit allowlist**, adding new plans, inbox items, or internal guides to `ai-assisted-development` never leaks downstream. Only edit `template-manifest.txt` when you deliberately add a new file that every adopted repository should receive. If a directory's own `README.md` accumulates template-specific links, place its clean downstream version under `scaffold/`.
