<div align="center">

# Roaphy

**Database operations, made boring.**

Small, self-hosted tools for MySQL, MariaDB and MongoDB — backup chains,
point-in-time restores and data exports on servers you already run.

</div>

---

## Projects

### [xtrachain](https://github.com/Roaphy/xtrachain) — backup chain manager for MySQL, MariaDB and Percona XtraBackup

[![latest release](https://img.shields.io/github/v/release/Roaphy/xtrachain)](https://github.com/Roaphy/xtrachain/releases/latest)

A Go CLI and local web UI for **full + incremental backup chains**:
back up, validate, prepare, restore to a point in time and prune old backups.

- Works with Percona XtraBackup on MySQL and `mariadb-backup` on MariaDB. Tool detection is automatic.
- `xtrachain full` / `xtrachain inc` — build a chain or run an increment on a schedule.
- `xtrachain verify` → `xtrachain prepare` → `xtrachain restore --at '2026-12-04 20:30'`.
- `xtrachain gui` — the same actions from a browser on `127.0.0.1:8765`.
- AES-256 encryption, QuickLZ compression for MariaDB, retention policies and a local web UI.
- Linux amd64 binary, `.tar.gz`, EL8/EL9 RPMs and Debian `.deb` with SLSA build provenance.

### [mongoscoop](https://github.com/Roaphy/mongoscoop) — MongoDB queries to Excel and CSV

[![latest release](https://img.shields.io/github/v/release/Roaphy/mongoscoop)](https://github.com/Roaphy/mongoscoop/releases/latest)

A Go binary with a browser page: pick a saved data source, paste a `mongosh` script,
press **Run**, download the result. For the colleague who needs the numbers, not the shell.

- `emit(rows)` in an ordinary `mongosh` script becomes the export.
- Excel (`.xlsx`) or CSV output; nested documents flatten to dotted columns, and dates and decimals come out readable.
- One static binary, RPM/DEB packages and the real `mongosh` — no driver, no runtime.

### Database benchmarks

Reproducible Rocky Linux 9 benchmarks using the xtrachain workload:

- [percona-mysql-showdown](https://github.com/Roaphy/percona-mysql-showdown) — Percona Server for MySQL 8.4 LTS with sysbench.
- [percona-mongo-showdown](https://github.com/Roaphy/percona-mongo-showdown) — Percona Server for MongoDB 8.0 with read/write tests.
- [percona-pg-showdown](https://github.com/Roaphy/percona-pg-showdown) — Percona Distribution for PostgreSQL 18 with pgbench.

---

## How the tools are built

| Rule | Why |
| --- | --- |
| One static Go program, packaged for RPM and DEB | install with `dnf` or `apt`, nothing to babysit |
| A web UI on `127.0.0.1` | usable without a terminal, invisible to the network |
| Read-only database logins | the tools report and copy; they never need to write |
| Security checks on the Go tools | CodeQL, Code Quality, OSV-Scanner, Dependabot and OpenSSF Scorecard |

## Community

- **Docs, bugs and feature requests:** see each repository's README, then open an issue in the relevant repository.
- **Paid support (any Roaphy repository):** email `ahmedhabeeb556@gmail.com` with the subject `[Roaphy Support]`. Paid work is agreed in writing before it starts. Never send passwords, tokens, keys, connection strings or customer data by email.
- **Security reports:** follow the repository `SECURITY.md`; do not open a public issue.
- **Contributing:** see [CONTRIBUTING.md](https://github.com/Roaphy/.github/blob/main/CONTRIBUTING.md) and [CODE_OF_CONDUCT.md](https://github.com/Roaphy/.github/blob/main/CODE_OF_CONDUCT.md).

## Licence

All Roaphy repositories are licensed under Apache-2.0. Each repository states
its licence in its `LICENSE` file. In `mongoscoop`, releases through `v3.2.2`
remain MIT-licensed; newer releases follow Apache-2.0.
