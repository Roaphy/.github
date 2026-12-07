<div align="center">

# Roaphy

**Database operations, made boring.**

Small, single-purpose tools that take the sharp edges off day-two database work —
MySQL/MariaDB backups and restores, MongoDB exports — on servers you already run.

[![License: MIT](https://img.shields.io/badge/license-MIT-3fb950.svg)](https://github.com/Roaphy/.github/blob/main/LICENSE)

</div>

---

## Projects

### [xtrachain](https://github.com/Roaphy/xtrachain) — XtraBackup chain manager

A Perl CLI and a local web UI for Percona XtraBackup **full + incremental chains**:
build, verify, prepare, restore to a point in time, prune — no hand-written flags.

- `xtrachain full` / `xtrachain inc` — a chain, or an increment every 15 minutes
- `xtrachain verify` → `xtrachain prepare` → `xtrachain restore --at '2026-12-04 20:30'`
- `xtrachain gui` — the same from a browser on `127.0.0.1:8765`
- Core Perl only, no CPAN; the MySQL password is stored AES-256 encrypted

### [mongoscoop](https://github.com/Roaphy/mongoscoop) — MongoDB queries to CSV

A Go binary with a browser page: pick a saved connection, paste a `mongosh` script,
press **Run**, download the CSV. For the colleague who needs the numbers, not the shell.

- `emit(rows)` in an ordinary `mongosh` script is what becomes the CSV
- Nested documents flatten to dotted columns; dates and decimals come out readable
- One static binary, one RPM, and the real `mongosh` — no driver, no runtime

### [xtrabackup-pitr-scripts](https://github.com/Roaphy/xtrabackup-pitr-scripts) — where this started

The first draft of the backup tooling: cron'd Bash for a weekly full and hourly
incrementals, plus a restore to the minute. The scripts were never published here —
[xtrachain](https://github.com/Roaphy/xtrachain) is the maintained version of that
same workflow.

---

## How these are built

| Rule | Why |
| --- | --- |
| One static program, one RPM, one systemd unit | install with `dnf`, nothing to babysit |
| A web UI on `127.0.0.1` | usable without a terminal, invisible to the network |
| Read-only database logins | the tools report and copy; they never need to write |

## Contributing

Issues and pull requests are welcome. Keep a change small, say which failure it
prevents, and say what you tested it against (distribution, database version).

## Licence

MIT — see [LICENSE](https://github.com/Roaphy/.github/blob/main/LICENSE).
