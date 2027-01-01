<div align="center">

<img src="https://raw.githubusercontent.com/Roaphy/.github/main/profile/roaphy-banner.png" width="760" alt="Roaphy: production-grade open-source tools for DBAs" />

**Minimal, auditable, built for real workloads.**

<a href="#why-roaphy">Why Roaphy</a> · <a href="#tool-catalog">Tools</a> · <a href="#engineering-standard">Standard</a> · <a href="#support-and-security">Support</a>

</div>

---

## Why Roaphy?

- **Roa · رؤى** is Arabic for "visions". We want every DBA to have a clear view of their databases.
- **Phy** comes from the physical layer, the base everything else runs on. It is the shared foundation under all our tools, whatever their names.

Roaphy builds small, self-hosted tools for database operations. Each tool does
one job, ships with a verifiable build, and keeps your data on servers you
already run.

## Tool catalog

| Tool | Engine / Scope | Stack | Status | Lead Maintainer |
| :---: | --- | --- | --- | --- |
| <img src="https://raw.githubusercontent.com/Roaphy/.github/main/profile/xtrachain.png" width="40" height="40" alt="xtrachain" /><br />[xtrachain](https://github.com/Roaphy/xtrachain) | MySQL, MariaDB and Percona XtraBackup backup chains: backup, verify, prepare, point-in-time restore, retention | Go | Incubating | [@Habeeb556](https://github.com/Habeeb556) |
| <img src="https://raw.githubusercontent.com/Roaphy/.github/main/profile/mongoscoop.png" width="40" height="40" alt="mongoscoop" /><br />[mongoscoop](https://github.com/Roaphy/mongoscoop) | MongoDB: run `mongosh` scripts in a browser page and export results to XLSX or CSV | Go | Incubating | [@Habeeb556](https://github.com/Habeeb556) |
| <img src="https://raw.githubusercontent.com/Roaphy/.github/main/profile/OraPgStream.png" width="40" height="40" alt="OraPgStream" /><br />[OraPgStream](https://github.com/Roaphy/OraPgStream) | Oracle to PostgreSQL change data capture (CDC) using LogMiner | Python | Incubating | [@Desho-1](https://github.com/Desho-1) |
| <img src="https://raw.githubusercontent.com/Roaphy/.github/main/profile/roaguard.png" width="40" height="40" alt="roaguard" /><br />[roaguard](https://github.com/Roaphy/roaguard) | MySQL, Percona Server/PXC, and PostgreSQL read-only security configuration auditor (CLI and embedded web GUI) | Go | Incubating | [@Habeeb556](https://github.com/Habeeb556) |

More tools are on the way.

Status tiers:

- **Production** — passes 100% of the Roaphy Gate.
- **Incubating** — onboarding toward the standard.

## Benchmarks

These repositories document reproducible Rocky Linux 9 database tuning and
benchmark runs. They are not tool releases and are not part of the tool catalog
above.

- [percona-mysql-showdown](https://github.com/Roaphy/percona-mysql-showdown) — Percona Server for MySQL 8.4 LTS with sysbench.
- [percona-mongo-showdown](https://github.com/Roaphy/percona-mongo-showdown) — Percona Server for MongoDB 8.0 with read/write tests.
- [percona-pg-showdown](https://github.com/Roaphy/percona-pg-showdown) — Percona Distribution for PostgreSQL 18 with pgbench.

## Engineering Standard

- **Verifiable builds** — releases build from tagged source in CI and publish checksums and build provenance. Users can rebuild any artifact.
- **SHA-pinned CI** — every third-party GitHub Action is pinned to a full 40-character commit SHA. Workflows declare least-privilege `permissions:` blocks. Go and Python repositories share the reusable workflows, security scans, and Roaphy Gate from [`Roaphy/.github`](https://github.com/Roaphy/.github).
- **Safe database defaults** — web interfaces bind to `127.0.0.1` by default. Network clients verify TLS certificates by default. Tools use read-only database logins where the task allows it. Secrets never appear in logs, issues, or reports.
- **Public support** — bugs and usage questions go to GitHub Issues and GitHub Discussions only. Security reports go through GitHub Private Vulnerability Reporting only. We do not publish personal email addresses.
- **Apache-2.0 per repository** — every repository includes its own Apache-2.0 `LICENSE` file. GitHub does not inherit licenses across repositories.

## Support and security

- **Bug reports and feature requests:** open an issue in the affected repository using its issue forms.
- **Questions and ideas:** use [GitHub Discussions](https://github.com/orgs/Roaphy/discussions), or the affected repository's Discussions tab when it is enabled.
- **Security vulnerabilities:** do not open a public issue. Use GitHub Private Vulnerability Reporting on the affected repository as described in [`SECURITY.md`](https://github.com/Roaphy/.github/blob/main/SECURITY.md).
- **Contributing:** read [`CONTRIBUTING.md`](https://github.com/Roaphy/.github/blob/main/CONTRIBUTING.md). The shared `CONTRIBUTING.md` and `SECURITY.md` apply to repositories that do not override them locally.

## License

All Roaphy repositories are licensed under Apache-2.0. Each repository states
its license in its own `LICENSE` file.
