# Release notes standard

Every Roaphy tool repository uses the same release name and body format. This
standard applies from a tool's first release and to every later release.

## Release name

`<DisplayName> <tag>`

The tag carries the leading `v`; the name repeats it. Examples:
`RoaGuard v0.2.0`, `xtrachain v0.4.2`, `mongoscoop v3.2.2`, `OraPgStream v0.1.0`.

| Repository | Display name |
| --- | --- |
| `roaguard` | `RoaGuard` |
| `roacheck` | `roacheck` |
| `xtrachain` | `xtrachain` |
| `mongoscoop` | `mongoscoop` |
| `OraPgStream` | `OraPgStream` |

New tool repositories use their repository name as the display name unless this
table is updated.

## Release body

Use this section order. Omit a section that has no content.

```markdown
## Highlights
- <short end-user change, one line>

## Breaking changes
- <what changed> — <what the user must do>

## What's Changed
* <PR title> by @<author> in #<PR number>
* ...

**Full Changelog**: https://github.com/Roaphy/<repo>/compare/<previous-tag>...<tag>
```

- Plain headings only. No emoji anywhere in the name or body.
- **Highlights** is optional: at most 3 bullets, one short line each, in plain
  end-user language. Say what the user can do now or what visibly changed for
  them. No developer or internal details. Do not list every change; What's
  Changed holds the full list.
- **Breaking changes** is mandatory when a release changes a default (port,
  bind address, config format, behaviour), removes something, or requires a
  manual upgrade action. State what changed and exactly what the user must do.
  Never bury a breaking change in the PR list.
- **What's Changed** and the **Full Changelog** line come from GitHub's
  generated release notes (`POST /repos/Roaphy/<repo>/releases/generate-notes`)
  with the release tag and the previous tag in version order. Do not hand-write
  or paraphrase the list.
- A repository's first release links
  `https://github.com/Roaphy/<repo>/commits/<tag>` instead of a compare link.
- There is no Notes, Fixes, or Security section, and no "What's new",
  Added/Changed/Fixed, files-attached list, container image digest, install or
  upgrade steps, or internal build details (compiler flags, checksum databases,
  re-tagging notes, licence/SPDX notices, checksum files).
- Do not mention security or sensitive issues in release notes. Security
  details belong in GitHub Private Vulnerability Reporting and advisories.
- A small release with no highlights and no breaking changes is just What's
  Changed plus the Full Changelog line.

Example:

```markdown
## Highlights
- New checks for MongoDB 7.0/8.0 and Redis/Valkey 7.2-9.x.
- Valkey checks now use the correct default port, 6379.

## Breaking changes
- The web console now runs on port 8766 instead of 8787. Update your bookmarks,
  scripts, and systemd units, or pass --listen to keep the old address.

## What's Changed
* feat(checks): add MongoDB 7.0/8.0 checks by @Habeeb556 in https://github.com/Roaphy/roaguard/pull/22
* ...

**Full Changelog**: https://github.com/Roaphy/roaguard/compare/v0.1.0...v0.2.0
```

## Releases with no pull requests

Early releases used direct commits, so their range has no merged PRs and the
generated notes contain only the Full Changelog link. For those releases, build
the What's Changed list from the commits in the tag range:

```text
* <type>(<scope>): <original commit subject> by @<author> in <full commit URL>
```

- Give every bullet a Conventional Commits type based on what the commit
  actually changed (inspect the diff, not the subject alone): `feat`, `fix`,
  `perf`, `refactor`, `docs`, `test`, `ci`, `chore`, `style`, `build`.
- Add a scope when it is obvious, for example `feat(ui):` or `docs(readme):`.
- Keep the original commit subject after the prefix. The prefix exists only in
  the release notes; never rewrite git history for it.
- Include only `feat`, `fix`, `perf`, and user-visible `refactor` commits.
  Exclude `docs`, `test`, `ci`, `chore`, `style`, and `build` commits, and
  refactors that users cannot see. Excluded commits stay visible in the Full
  Changelog compare link.
- Exclude merge commits and release/version-bump commits.
- When a range has both merged PRs and direct commits that are not part of a
  PR, add the direct commits in the same format after the generated PR bullets.
  The generated PR list stays unchanged.

Example:

```text
* feat: detect datadir, socket and datadir owner defaults from the running server by @Habeeb556 in https://github.com/Roaphy/xtrachain/commit/9810351032c39d72de35b34f8320164551830d32
```

## Automation in tool repositories

- Each tool repository has the same `.github/release.yml`, so generated notes
  stay flat: labels listed there are skipped, bot authors are excluded, and no
  custom categories are added.
- Release workflows set the release name to `<DisplayName> <tag>`.
- Per-release notes live in `.github/release-notes/<tag>.md`. The file is
  optional and may contain only `## Highlights` (1 to 3 single-line bullets)
  and `## Breaking changes` (at least one bullet). Anything else fails the
  release.
- `.github/scripts/release-body.py` validates the notes file, builds the body
  from the hand-written sections plus GitHub's generated What's Changed and
  Full Changelog, and drops other generated sections such as New Contributors.
- Tool repositories call the reusable `reusable-release-guard.yml` workflow
  from `Roaphy/.github` (pinned to a full commit SHA). It fails the release
  when a commit in the release range has a breaking change marker (`!:`,
  `BREAKING CHANGE`, or `BREAKING-CHANGE`) and the notes file has no
  `## Breaking changes` section. The guard captures the commit list before
  it searches it, so `grep -q` cannot close the pipe early under `pipefail`.
- `.github/scripts/test-release-guard.sh` tests the guard for the blocked,
  allowed-with-section, and no-marker cases. Each tool repository runs these
  tests in its `release-guard-test` workflow.
- Pull request titles follow Conventional Commits (`type(scope): summary`).
  The Roaphy Gate workflow and this repository's CI reject a pull request
  whose title does not match; automation authors (Dependabot, Renovate,
  GitHub Actions) are skipped. This keeps the type prefix on generated
  What's Changed bullets.
