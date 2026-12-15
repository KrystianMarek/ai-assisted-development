#!/usr/bin/env bash
# test/smoke-adopt.sh — end-to-end sanity check for adopt.sh.
# Creates throwaway directories/repos, runs adopt.sh across GNU/BSD/render-only/
# diff/dry-run modes, verifies zero broken Markdown links, and cleans up.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TEMPLATE="$(cd "$SCRIPT_DIR/.." && pwd)"

WORKDIR='' WORKDIR2='' WORKDIR3='' WORKDIR4='' WORKDIR5='' SHIMDIR='' BARE_REMOTE='' BARE_REMOTE2='' BARE_REMOTE4=''
cleanup() {
  if [[ -n "$WORKDIR3" && -d "$WORKDIR3/.git/hooks" ]]; then
    chmod 755 "$WORKDIR3/.git/hooks" 2>/dev/null || true
  fi
  rm -rf "${WORKDIR:-}" "${WORKDIR2:-}" "${WORKDIR3:-}" "${WORKDIR4:-}" "${WORKDIR5:-}" "${SHIMDIR:-}" "${BARE_REMOTE:-}" "${BARE_REMOTE2:-}" "${BARE_REMOTE4:-}"
}
trap cleanup EXIT

BARE_REMOTE="$(mktemp -d)"
git init --bare -q "$BARE_REMOTE"

WORKDIR="$(mktemp -d)"

git -C "$WORKDIR" init -q -b main
git -C "$WORKDIR" remote add origin "file://$BARE_REMOTE"

"$TEMPLATE/adopt.sh" --target "$WORKDIR" --role maintainer

fail=0
check() { if eval "$2"; then echo "  OK  $1"; else echo "  FAIL $1"; fail=1; fi }

check "AGENTS.md copied"                    "[[ -f '$WORKDIR/AGENTS.md' ]]"
check "CLAUDE.md is a symlink"              "[[ -L '$WORKDIR/CLAUDE.md' ]]"
check "doc/plans/README.md copied"          "[[ -f '$WORKDIR/doc/plans/README.md' ]]"
check ".beads/config.yaml present"          "[[ -f '$WORKDIR/.beads/config.yaml' ]]"
check "pre-commit hook exists"              "[[ -x '$WORKDIR/.git/hooks/pre-commit' ]]"
check "BEADS block present in hook"         "grep -q 'BEGIN BEADS INTEGRATION' '$WORKDIR/.git/hooks/pre-commit'"
check "BEADS block is ABOVE pre-commit exec" "awk '
  /BEGIN BEADS INTEGRATION/ { beads=NR }
  /END BEADS INTEGRATION/   { beads_end=NR }
  /^if \[/ { if (beads_end && beads_end < NR) { print \"ok\"; exit 0 } exit 1 }
' '$WORKDIR/.git/hooks/pre-commit' | grep -q ok"
check "beads.role configured"               "[[ \"\$(git -C '$WORKDIR' config beads.role)\" == 'maintainer' ]]"
check "adopt.sh NOT copied to target"        "[[ ! -e '$WORKDIR/adopt.sh' ]]"
check "template-manifest.txt NOT copied"     "[[ ! -e '$WORKDIR/template-manifest.txt' ]]"
check "scaffold/ dir NOT copied raw"         "[[ ! -e '$WORKDIR/scaffold' ]]"
check "adopting-with-script.md NOT copied"   "[[ ! -e '$WORKDIR/doc/development/adopting-with-script.md' ]]"
check "adopt-script plan NOT copied"         "[[ ! -e '$WORKDIR/doc/plans/2026-04-17-adopt-script.md' ]]"
check "adopt-sh feedback plan NOT copied"    "[[ ! -e '$WORKDIR/doc/plans/2026-04-20-adopt-sh-feedback.md' ]]"
check "llm-wiki migration plan NOT copied"   "[[ ! -e '$WORKDIR/doc/plans/2026-07-10-llm-wiki-migration.md' ]]"
check "log-external-hygiene plan NOT copied" "[[ ! -e '$WORKDIR/doc/plans/2026-09-28-log-external-hygiene.md' ]]"
check "allowlist plan NOT copied"            "[[ ! -e '$WORKDIR/doc/plans/2026-12-07-allowlist-base-export.md' ]]"
check "doc/inbox/ contains only README.md"   "[[ \"\$(find '$WORKDIR/doc/inbox' -maxdepth 1 -type f | wc -l | tr -d ' ')\" == '1' && -f '$WORKDIR/doc/inbox/README.md' ]]"
check "external/.gitignore copied"            "[[ -f '$WORKDIR/external/.gitignore' ]]"
check "external/readme.md copied"             "[[ -f '$WORKDIR/external/readme.md' ]]"
check "external/.gitignore ignores clones, not manifest pair" "git -C '$WORKDIR' check-ignore -q external/some-repo && git -C '$WORKDIR' check-ignore -q external/some-repo/file.txt && ! git -C '$WORKDIR' check-ignore -q external/readme.md && ! git -C '$WORKDIR' check-ignore -q external/.gitignore"
check "external/readme.md linked from doc/index.md" "grep -q 'external/readme.md' '$WORKDIR/doc/index.md'"
check "test/ directory NOT copied"           "[[ ! -e '$WORKDIR/test' ]]"
check "placeholder README written"           "grep -q 'TODO: one-paragraph description' '$WORKDIR/README.md'"
check "template README NOT leaked"           "! grep -q 'project template' '$WORKDIR/README.md'"
check "BEADS-INTEGRATION markers in AGENTS.md" "grep -q 'BEADS-INTEGRATION:BEGIN' '$WORKDIR/AGENTS.md'"

# Clean index scaffolds: zero template-internal links in plans/development/inbox READMEs.
check "doc/plans/README.md is clean scaffold"       "! grep -q '2026-04-17-adopt-script.md' '$WORKDIR/doc/plans/README.md'"
check "doc/development/README.md is clean scaffold" "! grep -q 'adopting-with-script.md' '$WORKDIR/doc/development/README.md'"
check "doc/inbox/README.md is clean scaffold"       "grep -q '_none yet_' '$WORKDIR/doc/inbox/README.md'"

# Zero broken relative Markdown links across all exported Markdown files.
check_links() {
  python3 - "$1" <<'PY'
import pathlib, re, sys
root = pathlib.Path(sys.argv[1]).resolve()
link_re = re.compile(r'\[[^\]]+\]\(([^)]+)\)')
broken = []
for md in sorted(root.rglob('*.md')):
    if '.git' in md.parts or '.beads' in md.parts:
        continue
    text = md.read_text(encoding='utf-8')
    # Strip fenced code blocks so template examples are not checked as live links.
    cleaned = re.sub(r'```.*?```', '', text, flags=re.DOTALL)
    for raw in link_re.findall(cleaned):
        if raw.startswith(('http://', 'https://', 'mailto:', '#')):
            continue
        target_rel = raw.split('#', 1)[0]
        if not target_rel:
            continue
        resolved = (md.parent / target_rel).resolve()
        if not resolved.exists():
            broken.append(f'{md.relative_to(root)} -> {raw}')
if broken:
    print('\n'.join(broken), file=sys.stderr)
    sys.exit(1)
PY
}
check "zero broken relative Markdown links" "check_links '$WORKDIR'"

# LLM Wiki: generic scaffolds ARE copied; the wiki catalog + lint runbook too.
check "doc/index.md copied"                  "[[ -f '$WORKDIR/doc/index.md' ]]"
check "doc/sources/README.md copied"         "[[ -f '$WORKDIR/doc/sources/README.md' ]]"
check "doc/considerations/README.md copied"  "[[ -f '$WORKDIR/doc/considerations/README.md' ]]"
check "doc/runbooks/wiki-lint.md copied"     "[[ -f '$WORKDIR/doc/runbooks/wiki-lint.md' ]]"
check "AGENTS.md has LLM Wiki schema section" "grep -q 'Project as an LLM Wiki' '$WORKDIR/AGENTS.md'"

# LLM Wiki: core pages are written as placeholders, not the template's own copies.
check "placeholder overview.md written"      "grep -q 'TODO: what this project does' '$WORKDIR/doc/overview.md'"
check "placeholder goals.md written"         "[[ -f '$WORKDIR/doc/goals.md' ]] && grep -q 'North star' '$WORKDIR/doc/goals.md'"
check "placeholder status.md written"        "[[ -f '$WORKDIR/doc/status.md' ]] && grep -q 'Last updated: TODO' '$WORKDIR/doc/status.md'"
check "placeholder log.md written"           "grep -q 'bootstrapped from ai-assisted-development' '$WORKDIR/doc/log.md'"
check "overview.md template content NOT leaked" "! grep -q 'is a project template for starting new repositories' '$WORKDIR/doc/overview.md'"
check "goals.md template content NOT leaked"  "! grep -q 'Zero-friction adoption' '$WORKDIR/doc/goals.md'"
check "status.md template content NOT leaked" "! grep -q 'v0.0.1' '$WORKDIR/doc/status.md'"
check "log.md template content NOT leaked"    "! grep -q 'LLM Wiki migration' '$WORKDIR/doc/log.md'"

# Verify real git push + bd dolt push against the local bare remote.
git -C "$WORKDIR" config user.name "Smoke Test"
git -C "$WORKDIR" config user.email "smoke@example.invalid"
git -C "$WORKDIR" add -A
git -C "$WORKDIR" commit -q --no-verify -m "Initial adoption"
check "git push to local bare remote succeeds" "git -C '$WORKDIR' push -q -u origin main && git --git-dir='$BARE_REMOTE' rev-parse --verify refs/heads/main >/dev/null"
check "bd dolt push to local bare remote succeeds" "(cd '$WORKDIR' && bd dolt push >/dev/null)"

# Simulate a user filling in Project Overview, a wiki page, external/readme.md,
# and a template-owned file, then re-run without --force. All user edits survive.
printf '\n# SMOKE-SENTINEL do-not-clobber\n' >> "$WORKDIR/AGENTS.md"
printf '\n# SMOKE-SENTINEL-OVERVIEW\n' >> "$WORKDIR/doc/overview.md"
printf '| demo-ref | https://example.invalid/demo.git | deadbeef | 2026-12-14 | test | - |\n' >> "$WORKDIR/external/readme.md"
printf '\n# SMOKE-SENTINEL-ML\n' >> "$WORKDIR/.markdownlint.yaml"
"$TEMPLATE/adopt.sh" --target "$WORKDIR" --role maintainer >/dev/null
check "re-run preserves user edits to AGENTS.md" "grep -q 'SMOKE-SENTINEL' '$WORKDIR/AGENTS.md'"
check "re-run preserves user edits to overview.md" "grep -q 'SMOKE-SENTINEL-OVERVIEW' '$WORKDIR/doc/overview.md'"
check "re-run preserves user edits to external/readme.md" "grep -q 'demo-ref' '$WORKDIR/external/readme.md'"

# --diff accurately reports modified vs unchanged without mutating anything.
# shellcheck disable=SC2034  # diff_out is consumed via eval inside check()
diff_out="$("$TEMPLATE/adopt.sh" --target "$WORKDIR" --diff)"
check "--diff reports modified AGENTS.md"         "grep -q '^MODIFIED  AGENTS.md$' <<<\"\$diff_out\""
check "--diff reports modified overview.md"       "grep -q '^MODIFIED  doc/overview.md$' <<<\"\$diff_out\""
check "--diff reports modified external/readme.md" "grep -q '^MODIFIED  external/readme.md$' <<<\"\$diff_out\""
check "--diff reports unchanged doc/index.md"     "grep -q '^UNCHANGED doc/index.md$' <<<\"\$diff_out\""

# Re-run WITH --force: resyncs template-owned files (.markdownlint.yaml) while
# NEVER clobbering project-maintained files (README.md, overview.md, external/readme.md).
"$TEMPLATE/adopt.sh" --target "$WORKDIR" --role maintainer --force >/dev/null
check "--force resyncs template-owned .markdownlint.yaml" "! grep -q 'SMOKE-SENTINEL-ML' '$WORKDIR/.markdownlint.yaml'"
check "--force preserves external/readme.md"              "grep -q 'demo-ref' '$WORKDIR/external/readme.md'"
check "--force preserves doc/overview.md"                 "grep -q 'SMOKE-SENTINEL-OVERVIEW' '$WORKDIR/doc/overview.md'"
check "--force preserves README.md"                       "grep -q 'TODO: one-paragraph description' '$WORKDIR/README.md'"

# Scenario 2: target already has a README — adopt.sh must leave it alone.
BARE_REMOTE2="$(mktemp -d)"
git init --bare -q "$BARE_REMOTE2"
WORKDIR2="$(mktemp -d)"
git -C "$WORKDIR2" init -q -b main
git -C "$WORKDIR2" remote add origin "file://$BARE_REMOTE2"
printf '# real project\n\nkeep me\n' > "$WORKDIR2/README.md"
"$TEMPLATE/adopt.sh" --target "$WORKDIR2" --role maintainer >/dev/null
check "pre-existing README.md preserved" "grep -q 'keep me' '$WORKDIR2/README.md'"
check "no placeholder appended to pre-existing README" "! grep -q 'TODO: one-paragraph description' '$WORKDIR2/README.md'"

# Scenario 3: .git/hooks/ is read-only — full adopt aborts with actionable error,
# while --dry-run and --diff succeed cleanly because they are strictly read-only.
WORKDIR3="$(mktemp -d)"
git -C "$WORKDIR3" init -q
chmod 555 "$WORKDIR3/.git/hooks"
set +e
# shellcheck disable=SC2034  # err_output is consumed via eval inside check()
err_output="$("$TEMPLATE/adopt.sh" --target "$WORKDIR3" --role maintainer 2>&1)"
rc=$?
"$TEMPLATE/adopt.sh" --target "$WORKDIR3" --dry-run >/dev/null 2>&1
dry_rc=$?
"$TEMPLATE/adopt.sh" --target "$WORKDIR3" --diff >/dev/null 2>&1
diff_rc=$?
set -e
chmod 755 "$WORKDIR3/.git/hooks"
check "read-only .git/hooks aborts with non-zero exit" "[[ $rc -ne 0 ]]"
check "read-only error mentions sandbox"               "grep -q 'sandboxed agent harnesses' <<<\"\$err_output\""
check "--dry-run succeeds with read-only .git/hooks"   "[[ $dry_rc -eq 0 ]]"
check "--diff succeeds with read-only .git/hooks"      "[[ $diff_rc -eq 0 ]]"

# Scenario 4: force the BSD copy path even on GNU-only hosts.
SHIMDIR="$(mktemp -d)"
cat > "$SHIMDIR/gtar" <<'SHIM'
#!/usr/bin/env bash
for a in "$@"; do
  case "$a" in
    --skip-old-files|--anchored|--strip-components=*) exit 2 ;;
  esac
done
exec tar "$@"
SHIM
chmod +x "$SHIMDIR/gtar"
BARE_REMOTE4="$(mktemp -d)"
git init --bare -q "$BARE_REMOTE4"
WORKDIR4="$(mktemp -d)"
git -C "$WORKDIR4" init -q -b main
git -C "$WORKDIR4" remote add origin "file://$BARE_REMOTE4"
PATH="$SHIMDIR:$PATH" "$TEMPLATE/adopt.sh" --target "$WORKDIR4" --role maintainer >/dev/null
check "BSD path: AGENTS.md copied"          "[[ -f '$WORKDIR4/AGENTS.md' ]]"
check "BSD path: CLAUDE.md symlink preserved" "[[ -L '$WORKDIR4/CLAUDE.md' ]]"
check "BSD path: doc/index.md copied"       "[[ -f '$WORKDIR4/doc/index.md' ]]"
check "BSD path: external/ manifest copied" "[[ -f '$WORKDIR4/external/.gitignore' && -f '$WORKDIR4/external/readme.md' ]]"
check "BSD path: clean doc/plans/README.md" "! grep -q '2026-04-17-adopt-script.md' '$WORKDIR4/doc/plans/README.md'"
check "BSD path: zero broken links"         "check_links '$WORKDIR4'"
check "BSD path: adopt.sh excluded"         "[[ ! -e '$WORKDIR4/adopt.sh' ]]"
check "BSD path: test/ excluded"            "[[ ! -e '$WORKDIR4/test' ]]"
check "BSD path: placeholder README written" "grep -q 'TODO: one-paragraph description' '$WORKDIR4/README.md'"
check "BSD path: overview placeholder written" "grep -q 'TODO: what this project does' '$WORKDIR4/doc/overview.md'"
printf '\n# SMOKE-SENTINEL-BSD\n' >> "$WORKDIR4/doc/overview.md"
printf '| bsd-ref | https://example.invalid/bsd.git | cafe1234 | 2026-12-14 | test | - |\n' >> "$WORKDIR4/external/readme.md"
printf '\n# SMOKE-SENTINEL-BSD-ML\n' >> "$WORKDIR4/.markdownlint.yaml"
PATH="$SHIMDIR:$PATH" "$TEMPLATE/adopt.sh" --target "$WORKDIR4" --role maintainer >/dev/null
check "BSD path: re-run preserves user edits" "grep -q 'SMOKE-SENTINEL-BSD' '$WORKDIR4/doc/overview.md' && grep -q 'bsd-ref' '$WORKDIR4/external/readme.md'"
PATH="$SHIMDIR:$PATH" "$TEMPLATE/adopt.sh" --target "$WORKDIR4" --role maintainer --force >/dev/null
check "BSD path: --force resyncs template-owned files, preserves external/readme.md" "! grep -q 'SMOKE-SENTINEL-BSD-ML' '$WORKDIR4/.markdownlint.yaml' && grep -q 'bsd-ref' '$WORKDIR4/external/readme.md' && grep -q 'SMOKE-SENTINEL-BSD' '$WORKDIR4/doc/overview.md'"

# Scenario 5: --render-only on a plain non-git directory (used by release-time composers).
WORKDIR5="$(mktemp -d)"
"$TEMPLATE/adopt.sh" --render-only --target "$WORKDIR5/rendered" >/dev/null
check "--render-only creates non-git output"      "[[ -f '$WORKDIR5/rendered/AGENTS.md' && ! -e '$WORKDIR5/rendered/.git' ]]"
check "--render-only does not initialize .beads"  "[[ ! -e '$WORKDIR5/rendered/.beads' ]]"
check "--render-only preserves CLAUDE.md symlink" "[[ -L '$WORKDIR5/rendered/CLAUDE.md' ]]"
check "--render-only includes external manifest"  "[[ -f '$WORKDIR5/rendered/external/.gitignore' && -f '$WORKDIR5/rendered/external/readme.md' ]]"
check "--render-only has zero broken links"       "check_links '$WORKDIR5/rendered'"

# Scenario 6: check-markdown-links pre-commit hook catches backtick-wrapped labels
# while ignoring links inside inline or fenced code spans.
# shellcheck disable=SC2016  # literal Markdown backticks are intentional
printf '\nSee `[ignored](missing-inline.md)` and [`bd`](../../AGENTS.md#broken).\n' >> "$WORKDIR/doc/goals.md"
set +e
# shellcheck disable=SC2034  # pc_link_out is consumed via eval inside check()
pc_link_out="$(cd "$WORKDIR" && pre-commit run check-markdown-links --files doc/goals.md 2>&1)"
pc_link_rc=$?
set -e
check "check-markdown-links fails on backtick-wrapped broken link" "[[ $pc_link_rc -ne 0 ]]"
check "check-markdown-links reports backtick-wrapped target" "grep -q '../../AGENTS.md#broken' <<<\"\$pc_link_out\""
check "check-markdown-links ignores inline-code example link" "! grep -q 'missing-inline.md' <<<\"\$pc_link_out\""

# Scenario 7: check-wiki-hygiene skips while Initialization Checklist is present,
# then enforces placeholder cleanup, doc/log.md header schema, and no orphan pages
# once AGENTS.md initialization is complete.
set +e
(cd "$WORKDIR" && pre-commit run check-wiki-hygiene --all-files >/dev/null 2>&1)
hyg_skip_rc=$?
set -e
check "check-wiki-hygiene skips before checklist removal" "[[ $hyg_skip_rc -eq 0 ]]"

# Remove the Initialization Checklist marker from AGENTS.md and plant an orphan page.
python3 - "$WORKDIR/AGENTS.md" <<'PY'
import pathlib, re, sys
p = pathlib.Path(sys.argv[1])
txt = p.read_text("utf-8")
txt = re.sub(r"(?:^---\s*\n+)?^## [^\n]*Project Initialization Checklist.*?(?=^## Project Overview)", "", txt, flags=re.S | re.M)
p.write_text(txt, "utf-8")
PY
printf '# Orphan Note\n\nUnlinked page.\n' > "$WORKDIR/doc/orphan.md"
set +e
# shellcheck disable=SC2034  # hyg_fail_out is consumed via eval inside check()
hyg_fail_out="$(cd "$WORKDIR" && pre-commit run check-wiki-hygiene --all-files 2>&1)"
hyg_fail_rc=$?
set -e
check "check-wiki-hygiene fails after checklist removal with placeholders/orphan" "[[ $hyg_fail_rc -ne 0 ]]"
check "check-wiki-hygiene flags README TODO placeholder" "grep -q 'TODO: one-paragraph description' <<<\"\$hyg_fail_out\""
check "check-wiki-hygiene flags [YYYY-MM-DD] log heading" "grep -q 'invalid heading' <<<\"\$hyg_fail_out\""
check "check-wiki-hygiene flags orphan wiki page" "grep -q 'orphan wiki page: doc/orphan.md' <<<\"\$hyg_fail_out\""

# Clean all placeholders, fix log header, and remove orphan -> must pass.
rm -f "$WORKDIR/doc/orphan.md"
python3 - "$WORKDIR" <<'PY'
import pathlib, sys
w = pathlib.Path(sys.argv[1])
ag = w / "AGENTS.md"
ag.write_text(
    ag.read_text("utf-8")
      .replace("_State in 2\u20133 sentences what this project does, who uses it, and the headline technology._", "Smoke project.")
      .replace("**Primary language / runtime:** _TBD_", "**Primary language / runtime:** Bash")
      .replace("**Package manager:** _TBD_", "**Package manager:** none"),
    "utf-8",
)
(w / "README.md").write_text("# Smoke\n\nReal description.\n", "utf-8")
(w / "doc/overview.md").write_text("# Overview\n\nReal overview.\n\n- [index](index.md)\n", "utf-8")
(w / "doc/goals.md").write_text("# Goals\n\n- Real goal.\n\n- [index](index.md)\n", "utf-8")
(w / "doc/log.md").write_text("# Log\n\n## [2026-12-14] progress | Initialized\n\nDone.\n", "utf-8")
PY
set +e
(cd "$WORKDIR" && pre-commit run check-wiki-hygiene --all-files >/dev/null 2>&1)
hyg_pass_rc=$?
set -e
check "check-wiki-hygiene passes once placeholders and orphans are resolved" "[[ $hyg_pass_rc -eq 0 ]]"

# Stray root-level Markdown doc outside doc/ must be rejected (even if untracked).
printf '# Done\n\nSummary.\n' > "$WORKDIR/TASK_COMPLETION.md"
set +e
# shellcheck disable=SC2034  # hyg_stray_out is consumed via eval inside check()
hyg_stray_out="$(cd "$WORKDIR" && pre-commit run check-wiki-hygiene --all-files 2>&1)"
hyg_stray_rc=$?
set -e
check "check-wiki-hygiene rejects stray root doc TASK_COMPLETION.md" "[[ $hyg_stray_rc -ne 0 ]]"
check "check-wiki-hygiene reports stray doc name" "grep -q 'stray doc outside doc/: TASK_COMPLETION.md' <<<\"\$hyg_stray_out\""
rm -f "$WORKDIR/TASK_COMPLETION.md"

# Scenario 8: .worktrees/ is git-ignored and check-worktree-location rejects
# linked worktrees outside PROJECT_GIT_ROOT/.worktrees/.
check ".gitignore ignores .worktrees/ entries" "git -C '$WORKDIR' check-ignore -q .worktrees/feature-a"
git -C "$WORKDIR" add -A
git -C "$WORKDIR" commit -q --no-verify -m "Clean wiki placeholders for worktree test"
git -C "$WORKDIR" worktree add -q -b wt-good "$WORKDIR/.worktrees/wt-good" HEAD
set +e
(cd "$WORKDIR" && pre-commit run check-worktree-location --all-files >/dev/null 2>&1)
wt_good_rc=$?
set -e
check "check-worktree-location allows worktree under .worktrees/" "[[ $wt_good_rc -eq 0 ]]"
git -C "$WORKDIR" worktree add -q -b wt-bad "$WORKDIR/wt-bad" HEAD
set +e
# shellcheck disable=SC2034  # wt_bad_out is consumed via eval inside check()
wt_bad_out="$(cd "$WORKDIR" && pre-commit run check-worktree-location --all-files 2>&1)"
wt_bad_rc=$?
set -e
check "check-worktree-location rejects root worktree" "[[ $wt_bad_rc -ne 0 ]]"
check "check-worktree-location names offending path" "grep -q 'worktree outside .worktrees/' <<<\"\$wt_bad_out\""
git -C "$WORKDIR" worktree remove --force "$WORKDIR/wt-bad"
git -C "$WORKDIR" worktree remove --force "$WORKDIR/.worktrees/wt-good"
git -C "$WORKDIR" branch -D wt-bad wt-good >/dev/null
if (( fail )); then echo "smoke test FAILED"; exit 1; else echo "smoke test passed"; fi
