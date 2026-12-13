#!/usr/bin/env bash
# adopt.sh — export the allowlisted base template into TARGET and (optionally)
# wire up pre-commit + bd.
# See ./AGENTS.md -> "Project Initialization Checklist" for the manual equivalent.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TARGET="${PWD}"
ROLE="maintainer"
REF="HEAD"
DRY_RUN=0
FORCE=0
RENDER_ONLY=0
DIFF_ONLY=0

usage() {
  cat <<'EOF'
Usage: adopt.sh [--target DIR] [--role ROLE] [--ref REF]
                [--render-only | --diff] [--dry-run] [--force] [--help]

  --target DIR    Directory or git repo to adopt the template into (default: $PWD).
  --role ROLE     Value for `git config beads.role` (default: maintainer).
  --ref REF       Git ref in this template repo to export from (default: HEAD).
  --render-only   Render allowlisted base files, clean index scaffolds, and
                  placeholders into DIR without touching .git, pre-commit, or bd.
                  Does not require DIR to be a git repository.
  --diff          Read-only comparison of the rendered base template against DIR
                  (prints ADD / UNCHANGED / MODIFIED per file). Makes no changes.
  --dry-run       Print the commands that would run; make no changes (read-only).
  --force         Resync template-owned files (overwrite existing ones).
                  Project-maintained files (README.md, external/readme.md, and
                  wiki core pages overview.md, goals.md, status.md, log.md) are
                  NEVER overwritten — placeholders are only written when absent.
  --help          Show this message.
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --target)      [[ $# -ge 2 ]] || { echo "--target requires DIR" >&2; exit 2; }
                   TARGET="$2"; shift 2 ;;
    --role)        [[ $# -ge 2 ]] || { echo "--role requires ROLE" >&2; exit 2; }
                   ROLE="$2"; shift 2 ;;
    --ref)         [[ $# -ge 2 ]] || { echo "--ref requires REF" >&2; exit 2; }
                   REF="$2"; shift 2 ;;
    --render-only) RENDER_ONLY=1; shift ;;
    --diff)        DIFF_ONLY=1;   shift ;;
    --dry-run)     DRY_RUN=1;     shift ;;
    --force)       FORCE=1;       shift ;;
    --help|-h)     usage; exit 0 ;;
    *) echo "unknown flag: $1" >&2; usage; exit 2 ;;
  esac
done

if [[ "$RENDER_ONLY" == 1 && "$DIFF_ONLY" == 1 ]]; then
  echo "adopt.sh: --render-only and --diff are mutually exclusive" >&2
  exit 2
fi

run() {
  if [[ "$DRY_RUN" == 1 ]]; then
    printf 'DRY:'
    printf ' %q' "$@"
    printf '\n'
  else
    "$@"
  fi
}

require_prereqs() {
  local missing=()
  command -v git >/dev/null 2>&1 || missing+=("git")
  if [[ "$RENDER_ONLY" == 0 && "$DIFF_ONLY" == 0 ]]; then
    command -v pre-commit  >/dev/null 2>&1 || missing+=("pre-commit (install: pip install pre-commit  OR  uv tool install pre-commit)")
    command -v dolt        >/dev/null 2>&1 || missing+=("dolt (install: see https://docs.dolthub.com/introduction/installation)")
    command -v bd          >/dev/null 2>&1 || missing+=("bd (install: curl -fsSL https://raw.githubusercontent.com/gastownhall/beads/main/scripts/install.sh | bash)")
  fi
  if (( ${#missing[@]} > 0 )); then
    printf 'Missing prerequisites:\n' >&2
    printf '  - %s\n' "${missing[@]}" >&2
    exit 1
  fi
}

validate_ref() {
  git -C "$SCRIPT_DIR" rev-parse --verify "${REF}^{commit}" >/dev/null 2>&1 \
    || { echo "adopt.sh: invalid git ref in template repo: $REF" >&2; exit 1; }
}

validate_target() {
  if [[ "$RENDER_ONLY" == 1 ]]; then
    if [[ ! -e "$TARGET" ]]; then
      if [[ "$DRY_RUN" == 1 ]]; then
        printf 'DRY: mkdir -p %q\n' "$TARGET"
      else
        mkdir -p "$TARGET"
      fi
    elif [[ ! -d "$TARGET" ]]; then
      echo "target exists and is not a directory: $TARGET" >&2
      exit 1
    fi
    return 0
  fi
  [[ -d "$TARGET" ]] || { echo "target is not a directory: $TARGET" >&2; exit 1; }
  if [[ "$DIFF_ONLY" == 1 ]]; then
    return 0
  fi
  git -C "$TARGET" rev-parse --git-dir >/dev/null 2>&1 \
    || { echo "target is not a git repo: $TARGET (run 'git init' first)" >&2; exit 1; }
}

check_git_writable() {
  local hooks_dir="$TARGET/.git/hooks"
  local config_file="$TARGET/.git/config"
  local probe
  if ! probe="$(mktemp "$hooks_dir/.adopt-write-test-XXXXXX" 2>/dev/null)"; then
    cat >&2 <<EOF
adopt.sh: $hooks_dir is not writable.

This commonly happens inside sandboxed agent harnesses (Claude Code, Codex,
Gemini) that mount .git/ read-only. Re-run this script outside the sandbox,
or grant the sandbox write access to .git/ in your host configuration.
EOF
    return 1
  fi
  rm -f "$probe"
  if [[ ! -w "$config_file" ]]; then
    cat >&2 <<EOF
adopt.sh: $config_file is not writable.

Same cause as the hooks case above — re-run outside the sandbox or fix
sandbox permissions so 'git config' can write to .git/config.
EOF
    return 1
  fi
}

# Explicit allowlist loaded from template-manifest.txt at $REF.
# Only listed paths (plus clean index scaffolds under scaffold/ and generated
# placeholders) are exported downstream; template-internal plans, inbox items,
# guides, and tests never leak.
ALLOWLIST_PATHS=()

load_allowlist() {
  ALLOWLIST_PATHS=()
  local line
  while IFS= read -r line; do
    line="${line%$'\r'}"
    [[ -z "$line" || "$line" == \#* ]] && continue
    ALLOWLIST_PATHS+=("$line")
  done < <(git -C "$SCRIPT_DIR" show "$REF:template-manifest.txt")
  if (( ${#ALLOWLIST_PATHS[@]} == 0 )); then
    echo "adopt.sh: template-manifest.txt at ref '$REF' is empty or unreadable" >&2
    exit 1
  fi
}

detect_toolchain() {
  # Probe GNU tar capabilities (--skip-old-files, --anchored, --strip-components)
  # rather than trusting uname or vendor strings. Success => GNU fast path;
  # failure => portable BSD staging path.
  if command -v gtar >/dev/null 2>&1; then
    TAR_BIN="gtar"
  else
    TAR_BIN="tar"
  fi
  local d
  d="$(mktemp -d)"
  mkdir -p "$d/src/sub" "$d/out"
  : > "$d/src/sub/probe"
  if "$TAR_BIN" -cf "$d/probe.tar" -C "$d/src" sub \
     && "$TAR_BIN" -xf "$d/probe.tar" --skip-old-files --anchored --strip-components=1 -C "$d/out" 2>/dev/null; then
    TAR_IS_GNU=1
  else
    TAR_IS_GNU=0
  fi
  rm -rf "$d"
}

copy_template_files() {
  local dst="$1"
  detect_toolchain
  if [[ "$TAR_IS_GNU" == 1 ]]; then
    copy_template_files_gnu "$dst"
  else
    copy_template_files_bsd "$dst"
  fi
}

copy_template_files_gnu() {
  local dst="$1"
  local -a base_cmd=("$TAR_BIN" -x)
  local -a scaf_cmd=("$TAR_BIN" -x --strip-components=1)
  if [[ "$FORCE" != 1 ]]; then
    base_cmd+=(--skip-old-files)
    scaf_cmd+=(--skip-old-files)
  fi
  base_cmd+=(-C "$dst")
  scaf_cmd+=(-C "$dst")
  if [[ "$DRY_RUN" == 1 ]]; then
    printf 'DRY: git -C %q archive %q -- (%d allowlisted paths) |' "$SCRIPT_DIR" "$REF" "${#ALLOWLIST_PATHS[@]}"
    printf ' %q' "${base_cmd[@]}"
    printf '\n'
    printf 'DRY: git -C %q archive %q -- scaffold |' "$SCRIPT_DIR" "$REF"
    printf ' %q' "${scaf_cmd[@]}"
    printf '\n'
    return 0
  fi
  git -C "$SCRIPT_DIR" archive "$REF" -- "${ALLOWLIST_PATHS[@]}" | "${base_cmd[@]}"
  git -C "$SCRIPT_DIR" archive "$REF" -- scaffold | "${scaf_cmd[@]}"
}

copy_template_files_bsd() {
  local dst="$1"
  if [[ "$DRY_RUN" == 1 ]]; then
    printf 'DRY: git -C %q archive %q -- (%d allowlisted paths) | %s -x -C <staging>/base\n' \
      "$SCRIPT_DIR" "$REF" "${#ALLOWLIST_PATHS[@]}" "$TAR_BIN"
    printf 'DRY: git -C %q archive %q -- scaffold | %s -x -C <staging>/scaf\n' \
      "$SCRIPT_DIR" "$REF" "$TAR_BIN"
    printf 'DRY: copy <staging> -> %q (skip existing files' "$dst"
    [[ "$FORCE" == 1 ]] && printf ', --force overwrites'
    printf ')\n'
    return 0
  fi
  local staging
  staging="$(mktemp -d)"
  # shellcheck disable=SC2064  # expand $staging now so the trap targets this dir
  trap "rm -rf '$staging'" RETURN
  mkdir -p "$staging/base" "$staging/scaf"
  git -C "$SCRIPT_DIR" archive "$REF" -- "${ALLOWLIST_PATHS[@]}" | "$TAR_BIN" -x -C "$staging/base"
  git -C "$SCRIPT_DIR" archive "$REF" -- scaffold | "$TAR_BIN" -x -C "$staging/scaf"
  copy_skip_existing "$staging/base" "$dst"
  copy_skip_existing "$staging/scaf/scaffold" "$dst"
}

copy_skip_existing() {
  local src="$1" dst="$2" path rel target
  while IFS= read -r -d '' path; do
    [[ "$path" == "$src" ]] && continue
    rel="${path#"$src"/}"
    target="$dst/$rel"
    if [[ -d "$path" && ! -L "$path" ]]; then
      mkdir -p "$target"
      continue
    fi
    if [[ ( -e "$target" || -L "$target" ) && "$FORCE" != 1 ]]; then
      continue
    fi
    mkdir -p "$(dirname "$target")"
    cp -Pf "$path" "$target"
  done < <(find "$src" -print0)
}

write_placeholder_readme() {
  local dst="$1"
  local readme="$dst/README.md"
  if [[ -f "$readme" ]]; then
    [[ "$DIFF_ONLY" == 1 ]] || echo "README.md already exists in $dst, leaving it alone"
    return 0
  fi
  if [[ "$DRY_RUN" == 1 ]]; then
    printf 'DRY: write placeholder README.md to %q\n' "$readme"
    return 0
  fi
  cat > "$readme" <<'EOF'
# <project name>

TODO: one-paragraph description of this project.

This repository was bootstrapped from
[`ai-assisted-development`](https://github.com/krystianmarek/ai-assisted-development).
See [`AGENTS.md`](./AGENTS.md) for agent workflow and conventions.
EOF
}

write_wiki_placeholders() {
  local dst="$1"
  local doc="$dst/doc"
  local -a pages=(overview.md goals.md status.md log.md)
  local page path
  for page in "${pages[@]}"; do
    path="$doc/$page"
    if [[ -f "$path" ]]; then
      [[ "$DIFF_ONLY" == 1 ]] || echo "doc/$page already exists in $dst, leaving it alone"
      continue
    fi
    if [[ "$DRY_RUN" == 1 ]]; then
      printf 'DRY: write placeholder doc/%s to %q\n' "$page" "$path"
      continue
    fi
    mkdir -p "$doc"
    case "$page" in
      overview.md) cat > "$path" <<'EOF'
# Overview

The synthesis front page of this wiki — the high-level idea, kept current as the
project evolves. Start here, then follow the links.

## What this is

TODO: what this project does, who uses it, and the headline technology.

**Primary language / runtime:** TODO
**Package manager:** TODO

## The core idea

This project's `doc/` tree is maintained as a development-focused LLM Wiki — a
persistent, compounding, interlinked knowledge base that agents keep current.
See [AGENTS.md → Project as an LLM Wiki](../AGENTS.md#project-as-an-llm-wiki).

## Related

- [goals.md](goals.md) · [status.md](status.md) · [index.md](index.md)
- [../README.md](../README.md) · [../AGENTS.md](../AGENTS.md)
EOF
        ;;
      goals.md) cat > "$path" <<'EOF'
# Goals

Long-horizon (north star) and short-horizon (current cycle) goals. When a goal
is met, move it to "Achieved"; when direction changes, revise it and note the
change in [log.md](log.md).

## North star (long horizon)

- TODO: the durable direction that rarely changes.

## Current cycle (short horizon)

- [ ] TODO: concrete goals for the active cycle (link `bd` tickets).

## Achieved

- _nothing yet_

## Related

- [overview.md](overview.md) · [status.md](status.md)
- [vision/](vision/README.md) · [plans/](plans/README.md)
EOF
        ;;
      status.md) cat > "$path" <<'EOF'
# Status

Current progress snapshot — the narrative complement to `bd status`. Refresh on
any status change and during each [wiki-lint](runbooks/wiki-lint.md) pass. For
the live work queue, run `bd ready` and `bd status`.

_Last updated: TODO_

## In progress

- TODO

## Done recently

- TODO

## Blocked / waiting

- _none_

## Next up

- TODO

## Related

- [goals.md](goals.md) · [log.md](log.md) · [index.md](index.md)
EOF
        ;;
      log.md) cat > "$path" <<'EOF'
# Wiki Log

Append-only chronological record of wiki activity. **Newest entries at the top.**

Each entry starts with a consistent prefix so the log is greppable:

```
## [YYYY-MM-DD] <type> | <title>
```

Types: `ingest`, `decision`, `progress`, `lint`.
Timeline: `grep "^## \[" doc/log.md | head`.

---

## [YYYY-MM-DD] progress | Project bootstrapped from ai-assisted-development template

TODO: replace with the first real log entry.
EOF
        ;;
    esac
  done
}

write_external_readme_placeholder() {
  local dst="$1"
  local path="$dst/external/readme.md"
  if ! git -C "$SCRIPT_DIR" cat-file -e "$REF:external/readme.md" 2>/dev/null; then
    return 0
  fi
  if [[ -f "$path" ]]; then
    [[ "$DIFF_ONLY" == 1 ]] || echo "external/readme.md already exists in $dst, leaving it alone"
    return 0
  fi
  if [[ "$DRY_RUN" == 1 ]]; then
    printf 'DRY: write placeholder external/readme.md to %q\n' "$path"
    return 0
  fi
  mkdir -p "$dst/external"
  git -C "$SCRIPT_DIR" show "$REF:external/readme.md" > "$path"
}

run_diff() {
  local staging
  staging="$(mktemp -d)"
  # shellcheck disable=SC2064  # expand $staging now so the trap targets this dir
  trap "rm -rf '$staging'" RETURN
  local saved_force="$FORCE" saved_dry="$DRY_RUN"
  FORCE=1
  DRY_RUN=0
  copy_template_files "$staging"
  write_placeholder_readme "$staging"
  write_wiki_placeholders "$staging"
  write_external_readme_placeholder "$staging"
  FORCE="$saved_force"
  DRY_RUN="$saved_dry"

  local add=0 unchanged=0 modified=0
  local path rel dst_path src_link dst_link
  while IFS= read -r path; do
    rel="${path#"$staging"/}"
    dst_path="$TARGET/$rel"
    if [[ ! -e "$dst_path" && ! -L "$dst_path" ]]; then
      printf 'ADD       %s\n' "$rel"
      add=$((add + 1))
    elif [[ -L "$path" ]]; then
      src_link="$(readlink "$path")"
      if [[ -L "$dst_path" ]]; then
        dst_link="$(readlink "$dst_path")"
        if [[ "$src_link" == "$dst_link" ]]; then
          printf 'UNCHANGED %s\n' "$rel"
          unchanged=$((unchanged + 1))
        else
          printf 'MODIFIED  %s\n' "$rel"
          modified=$((modified + 1))
        fi
      else
        printf 'MODIFIED  %s\n' "$rel"
        modified=$((modified + 1))
      fi
    elif [[ -f "$dst_path" && ! -L "$dst_path" ]] && cmp -s "$path" "$dst_path"; then
      printf 'UNCHANGED %s\n' "$rel"
      unchanged=$((unchanged + 1))
    else
      printf 'MODIFIED  %s\n' "$rel"
      modified=$((modified + 1))
    fi
  done < <(find "$staging" \( -type f -o -type l \) | LC_ALL=C sort)

  printf 'Summary: %d add, %d unchanged, %d modified\n' "$add" "$unchanged" "$modified"
}

install_precommit() {
  if [[ "$DRY_RUN" == 1 ]]; then
    printf 'DRY: (cd %q && pre-commit install)\n' "$TARGET"
    return 0
  fi
  [[ -f "$TARGET/.pre-commit-config.yaml" ]] \
    || { echo "no .pre-commit-config.yaml in $TARGET — copy_template_files must run first" >&2; return 1; }
  if [[ -f "$TARGET/.git/hooks/pre-commit" ]] \
    && grep -q "BEGIN BEADS INTEGRATION" "$TARGET/.git/hooks/pre-commit"; then
    echo "pre-commit hook already merged with BEADS in $TARGET, skipping pre-commit install"
    return 0
  fi
  (cd "$TARGET" && pre-commit install)
}

wire_bd_hook() {
  local hook="$TARGET/.git/hooks/pre-commit"
  if [[ -f "$hook" ]] && grep -q "BEGIN BEADS INTEGRATION" "$hook"; then
    echo "BEADS block already present in $hook, skipping"
    return 0
  fi
  if [[ "$DRY_RUN" == 1 ]]; then
    printf 'DRY: would prepend BEADS block to %s\n' "$hook"
    return 0
  fi
  local source="$TARGET/.beads/hooks/pre-commit"
  [[ -f "$source" ]] || { echo "expected $source after bd init, not found" >&2; return 1; }
  local beads_block
  beads_block="$(sed -n '/BEGIN BEADS INTEGRATION/,/END BEADS INTEGRATION/p' "$source")"
  [[ -n "$beads_block" ]] || { echo "could not extract BEADS block from $source" >&2; return 1; }
  local current
  current="$(cat "$hook")"
  if [[ "$current" == '#!'*$'\n'* ]]; then
    current="${current#*$'\n'}"
  fi
  {
    printf '#!/usr/bin/env bash\n'
    printf '%s\n\n' "$beads_block"
    printf '%s\n' "$current"
  } > "$hook.new"
  mv "$hook.new" "$hook"
  chmod +x "$hook"
  git -C "$TARGET" config --unset core.hooksPath 2>/dev/null || true
}

set_role() {
  run git -C "$TARGET" config beads.role "$ROLE"
}

report_next_steps() {
  if [[ "$RENDER_ONLY" == 1 ]]; then
    cat <<EOF

Render complete (--render-only from ref '$REF'). No .git, pre-commit, or bd
changes were made to $TARGET.
EOF
    return 0
  fi
  cat <<EOF

Adoption complete. Manual follow-ups:

  1. Edit $TARGET/AGENTS.md — replace the Project Overview placeholder and
     populate Development Conventions. Delete the Project Initialization
     Checklist section when you are done.
  2. Edit $TARGET/README.md — replace the TODO placeholder with a real
     project description (or, if you kept a pre-existing README, leave it).
  3. Commit, then:
       git -C $TARGET push -u origin main
       (cd $TARGET && bd dolt push)

Run ./adopt.sh --help to see all flags.
EOF
}

bd_init() {
  if [[ -f "$TARGET/.beads/config.yaml" ]]; then
    echo "bd already initialised in $TARGET, skipping bd init"
    return 0
  fi
  if [[ "$DRY_RUN" == 1 ]]; then
    printf 'DRY: (cd %q && bd init)\n' "$TARGET"
    return 0
  fi
  local rc=0
  (cd "$TARGET" && bd init) || rc=$?
  if [[ $rc -ne 0 ]]; then
    if [[ -f "$TARGET/.beads/config.yaml" && -f "$TARGET/.beads/hooks/pre-commit" ]]; then
      echo "WARN: 'bd init' exited $rc but critical files are in place. Known bug: updateAgentFile panic on template-fresh AGENTS.md." >&2
    else
      echo "bd init failed ($rc) and no .beads state was produced — aborting." >&2
      return $rc
    fi
  fi
}

ensure_beads_markers() {
  local agents="$TARGET/AGENTS.md"
  [[ -f "$agents" ]] || return 0
  if grep -q 'BEADS-INTEGRATION:BEGIN' "$agents"; then
    return 0
  fi
  if [[ "$DRY_RUN" == 1 ]]; then
    printf 'DRY: append BEADS-INTEGRATION marker block to %q\n' "$agents"
    return 0
  fi
  local tmp
  tmp="$(mktemp "$agents.adopt.XXXXXX")"
  cat "$agents" > "$tmp"
  cat >> "$tmp" <<'EOF'

<!-- BEADS-INTEGRATION:BEGIN -->
<!-- Managed by bd (beads). Do not hand-edit between these markers. -->
<!-- Region reserved by adopt.sh because 'bd init' updateAgentFile panicked; -->
<!-- a subsequent successful 'bd init' will populate this block. -->
<!-- BEADS-INTEGRATION:END -->
EOF
  mv -f "$tmp" "$agents"
}

main() {
  require_prereqs
  validate_ref
  validate_target
  load_allowlist

  if [[ "$DIFF_ONLY" == 1 ]]; then
    run_diff
    return 0
  fi

  if [[ "$RENDER_ONLY" == 0 && "$DRY_RUN" == 0 ]]; then
    check_git_writable
  fi

  copy_template_files "$TARGET"
  write_placeholder_readme "$TARGET"
  write_wiki_placeholders "$TARGET"
  write_external_readme_placeholder "$TARGET"

  if [[ "$RENDER_ONLY" == 1 ]]; then
    report_next_steps
    return 0
  fi

  install_precommit
  bd_init
  ensure_beads_markers
  wire_bd_hook
  set_role
  report_next_steps
}

main
