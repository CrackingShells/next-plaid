# Fork tooling: `cs/integration`

Fork-only lane for `CrackingShells/next-plaid`. Nothing here is proposed upstream.

## Branches

| Branch | Role |
|:--|:--|
| `main` | mirror of `origin/main`; never committed to |
| `feat/*` | one branch per upstream PR (PR head) |
| `cs/tooling` | this branch: the rebuild script and its documentation |
| `cs/integration` | rebuilt, never hand-edited: `origin/main` + pending `feat/*` + one version commit; tagged `cs-<base>-<n>` |

## Pending branches

`scripts/cs-pending.txt` lists what `cs/integration` merges, in order. Remove a line when its
upstream PR merges; add one when a new PR branch exists.

| Branch | Upstream PR | State |
|:--|:--|:--|
| `feat/markdown-sections` | lightonai/next-plaid#212 | open |
| `feat/unit-range` | lightonai/next-plaid#214 | open |
| `feat/match-lines` | draft, awaiting approval | complete, not opened |

## Rebuild

```bash
scripts/cs-integrate.sh --dry-run   # print the plan
scripts/cs-integrate.sh             # rebuild, tag, force-with-lease push
```

The script runs in a dedicated worktree (`../next-plaid-integration` by default,
`CS_INTEGRATION_WORKTREE` overrides) so `cs/tooling` stays checked out. It stops on the first
merge conflict, names the branch, and pushes nothing.

Cadence: every upstream release, before any release that claims the new behaviour, and after a
pending PR merges.

## Install

```bash
cargo install --locked --force \
  --git https://github.com/CrackingShells/next-plaid --branch cs/integration colgrep
```

`colgrep --version` shows `<base>+cs.<n>`; tags `cs-<base>-<n>` are the rollback path.

## Retirement

`install/markdown-sections` was tagged `cs-install-1.8.5` and deleted on 2026-12-10, after the
second `cs/integration` build (`1.8.5+cs.2`) included both range fixes. `cs/integration` is the
only install lane.
