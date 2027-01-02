# Roaphy `.github`

Shared organization profile, community health files, reusable workflows, and
baseline config templates for Roaphy. There is no application code here.

Repositories without their own `SECURITY.md`, `CONTRIBUTING.md`, `SUPPORT.md`,
issue templates, or pull request template inherit the files in this repository.

> **License note:** GitHub does **not** inherit `LICENSE` across repositories.
> `Roaphy/.github` has its own Apache-2.0 [`LICENSE`](LICENSE) for the workflows,
> scripts, and templates in this repository. Every individual tool repository
> must include its own Apache-2.0 `LICENSE` file.

## Organization profile

- [`profile/README.md`](profile/README.md) renders at <https://github.com/Roaphy>.

## Shared community health files

- [`CONTRIBUTING.md`](CONTRIBUTING.md) — pull request workflow, Conventional Commits, Go and Python local checks, and the Roaphy Gate.
- [`RELEASES.md`](RELEASES.md) — release name and body standard for every Roaphy tool repository, including the no-PRs commit fallback.
- [`SECURITY.md`](SECURITY.md) — vulnerability reports through GitHub Private Vulnerability Reporting only.
- [`SUPPORT.md`](SUPPORT.md) — GitHub Issues and GitHub Discussions only; no personal email addresses.
- [`.github/ISSUE_TEMPLATE/`](.github/ISSUE_TEMPLATE) — bug report and feature request forms, plus contact links.
- [`.github/PULL_REQUEST_TEMPLATE.md`](.github/PULL_REQUEST_TEMPLATE.md) — lean pull request checklist.

## Shared workflows

Call a reusable workflow with a full 40-character commit SHA. Only local `./`
references are exempt from pinning.

- [`.github/workflows/reusable-go.yml`](.github/workflows/reusable-go.yml) — Go CI: `gofmt`, `go vet`, `go test -race`, `golangci-lint` v2, and `govulncheck`.
- [`.github/workflows/reusable-python.yml`](.github/workflows/reusable-python.yml) — Python CI: lockfile or pinned-dependency check, `ruff format --check`, `ruff check`, `pytest`, and opt-in `pip-audit`.
- [`.github/workflows/reusable-security.yml`](.github/workflows/reusable-security.yml) — OpenSSF Scorecard (default-branch push, schedule, and manual runs only), OSV-Scanner (PR diff scan on `pull_request`, full scan on other events), and conditional Trivy scans for container images (`Dockerfile`) and IaC (`deploy/` or `k8s/`).
- [`.github/workflows/reusable-roaphy-gate.yml`](.github/workflows/reusable-roaphy-gate.yml) — runs [`.github/scripts/roaphy-gate.sh`](.github/scripts/roaphy-gate.sh) against the caller repository.
- [`.github/workflows/go-security.yml`](.github/workflows/go-security.yml) — legacy Go security scans, kept unchanged for existing callers until they migrate.
- [`.github/workflows/ci.yml`](.github/workflows/ci.yml) — self-check for this repository: YAML syntax, ShellCheck, and the Roaphy Gate.

[`.github/dependabot.yml`](.github/dependabot.yml) enables weekly Dependabot updates
for SHA-pinned GitHub Actions in this repository.

Example caller:

```yaml
jobs:
  go:
    uses: Roaphy/.github/.github/workflows/reusable-go.yml@<full-40-character-commit-sha>
    permissions:
      contents: read
```

CodeQL, Dependabot alerts, secret scanning with push protection, and private
vulnerability reporting are configured at the GitHub organization level. The
shared security workflow does not duplicate CodeQL.

## Baseline templates

Copy the files from [`templates/`](templates) into a repository and adapt them:

- `templates/.editorconfig`, `templates/.gitattributes`, `templates/gitignore-base`, `templates/gitignore-go`, `templates/gitignore-python`
- `templates/golangci.v2.yml` — lean golangci-lint v2 config
- `templates/MAINTAINERS.md`, `templates/AUTHORS`
- `templates/NOTICE.individual`, `templates/NOTICE.collaborative`
- `templates/dependabot.yml` — copy to `.github/dependabot.yml` for weekly `github-actions` updates

`Roaphy/.github` uses the same baseline files at its root so the Roaphy Gate
passes when run against this repository itself.

## License

`Roaphy/.github` is licensed under Apache-2.0. See [`LICENSE`](LICENSE).
GitHub does **not** inherit `LICENSE` across repositories. Every tool repository
must include its own Apache-2.0 `LICENSE` file with the complete Apache License
2.0 text.
