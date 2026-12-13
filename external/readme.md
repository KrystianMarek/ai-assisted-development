# external/

Reference clones of third-party repositories this project integrates with,
imitates, or compares against. Clones are local working aids, never part of
the project.

**The clones are read-only; this file is not.** Together with
`external/.gitignore`, this manifest pair is all that gets committed in
`external/`, and `external/readme.md` is expected to be maintained: every
clone added or removed must be reflected in the index table below, so a fresh
checkout stays reproducible.

## Rules

- **Clones are read-only.** Never modify, patch, or build from inside a
  clone. Record findings in `doc/` instead.
- **Never a dependency.** Code here must never be imported, vendored, copied,
  or symlinked into the project. If a clone contains something you need, add a
  real pinned dependency instead.
- **Clones are never committed.** The `.gitignore` in this directory ignores
  everything except this manifest pair (`.gitignore` and `readme.md`), so
  clones stay local. The index table below is
  the manifest that makes a fresh checkout reproducible: anyone (or any
  agent) can re-clone the exact ref from the table.
- **Keep the index current.** Whenever a clone is added or removed, update
  the table in the same change.
- **Every clone gets an analysis page.** Pair each clone with a dated page in
  `doc/sources/` (`YYYY-MM-DD-<repo>-analysis.md`) recording what was learned
  and why the clone was worth keeping.

## Adding a clone

```bash
git clone <origin-url> external/<directory>
git -C external/<directory> rev-parse HEAD   # record this ref in the table
```

Then add a row below and create the analysis page in `doc/sources/`.

## Index

| Directory | Origin URL | Ref (commit/tag) | Cloned | Why | Analysis page |
|---|---|---|---|---|---|
| _none yet_ | — | — | — | — | — |

## Related

- [doc/sources/README.md](../doc/sources/README.md) — where analysis pages live
- [doc/index.md](../doc/index.md) — wiki catalog
