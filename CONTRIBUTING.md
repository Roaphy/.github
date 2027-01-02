# Contributing to Roaphy projects

Thank you for your interest. Roaphy repositories hold small, self-hosted
database tools and reproducible benchmark notes. This guide is the default for
repositories that do not provide their own `CONTRIBUTING.md`.

## Before you start

- For a bug, open an issue using the bug report form in the affected repository.
- For a feature or question, open an issue using the feature request form, or use GitHub Discussions when it is enabled in that repository.
- For a security problem, do not open a public issue. Follow [`SECURITY.md`](https://github.com/Roaphy/.github/blob/main/SECURITY.md) and use GitHub Private Vulnerability Reporting.
- For a large change, open an issue first so the scope can be agreed.

## Pull request workflow

1. Fork the repository and create a branch from `main`.
2. Keep one problem per pull request. Keep the diff small and focused.
3. Follow the existing style and configuration in the repository.
4. Update documentation and `CHANGELOG.md` when behavior changes. Releases follow [`RELEASES.md`](RELEASES.md) for release names and notes.
5. Do not commit secrets, credentials, private keys, `.env` files, or real customer data.
6. Open the pull request and fill in the checklist. Describe the failure it prevents, what you tested, and the OS and database versions you used.
7. Link the issue when one exists, and be ready to make small review changes.

## Commit messages: Conventional Commits

Use [Conventional Commits](https://www.conventionalcommits.org/en/v1.0.0/):

```text
<type>(<optional scope>): <summary>

[optional body]

[optional footer]
```

Common types: `feat`, `fix`, `docs`, `refactor`, `test`, `chore`, `ci`, `build`, `perf`.
Mark a breaking change with `!` after the type or scope, or with a `BREAKING CHANGE:` footer.

Pull request titles use the same Conventional Commits format (`type(scope): summary`) and are
checked by CI and the Roaphy Gate. Allowed types are `feat`, `fix`, `perf`, `refactor`, `docs`,
`test`, `ci`, `chore`, `style`, `build`, and `revert`. Pull requests from Dependabot, Renovate,
and GitHub Actions are skipped.

Examples:

- `feat(restore): add point-in-time restore by timestamp`
- `fix(export): handle null values in nested MongoDB documents`
- `docs: update install steps for Rocky Linux 9`
- `ci!: pin all actions to full commit SHAs`

## Local checks

### Go repositories

```bash
gofmt -w .                     # format
gofmt -l .                     # must print nothing
go vet ./...
go test -race ./...
golangci-lint run              # with the golangci-lint v2 config from templates/golangci.v2.yml
govulncheck ./...
```

### Python repositories

Use a lockfile (`uv.lock`, `poetry.lock`, `pdm.lock`, `Pipfile.lock`, or
`requirements.lock`) or a `requirements.txt` that pins every dependency with `==`.

```bash
ruff format --check .
ruff check .
pytest
pip-audit                      # optional locally; the shared security workflow uses OSV-Scanner
```

## The Roaphy Gate

The Gate script is
[`.github/scripts/roaphy-gate.sh`](https://github.com/Roaphy/.github/blob/main/.github/scripts/roaphy-gate.sh).
Call it from the reusable workflow
[`reusable-roaphy-gate.yml`](https://github.com/Roaphy/.github/blob/main/.github/workflows/reusable-roaphy-gate.yml)
with a full 40-character commit SHA. A pull request must pass the Gate before
merge.

The Gate fails when:

- a required file is missing: `LICENSE`, `AUTHORS`, `MAINTAINERS.md`, `README.md`, `.gitignore`, `.gitattributes`, or `.editorconfig`;
- `LICENSE` does not contain the Apache License 2.0 text (`Apache License` and `Version 2.0`);
- any `.github/workflows/*.yml` file uses an action or reusable workflow that is not pinned to a full 40-character commit SHA (only local `./` references are exempt), or lacks an explicit top-level `permissions:` block;
- the repository tracks scratch or secret artifacts: `.tmpedit/`, `.env`, `*.pem`, `*.key`, or `*.bundle`;
- `README.md` contains a personal email address (fenced code blocks are ignored), more than 4 top-level badges, or a broken relative file link.
- a pull request title does not follow Conventional Commits.
- a workflow `run` step or tracked shell script pipes into an early-exit reader (`head`, `grep -q`/`-m`/`-l`/`-L`, `sed` `q`/`Q`, `awk` `exit`, or bare `read`) while `pipefail` is active.

Maturity tiers:

- **Production** — runs the Gate with `strict: true` (the default) and passes 100% of it.
- **Incubating** — runs the Gate with `strict: false`. Findings are warnings while the repository onboards toward the standard.

## License

By contributing, you agree that your contributions are licensed under
Apache-2.0. Each repository includes its own Apache-2.0 `LICENSE` file; GitHub
does not inherit licenses across repositories.
