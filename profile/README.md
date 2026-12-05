<div align="center">

# Roaphy

**Database operations, made boring.**

Tools that take the sharp edges off MySQL / MariaDB backups, restores and day-two work.

[![License: MIT](https://img.shields.io/badge/license-MIT-3fb950.svg)](LICENSE)

</div>

---

## Projects

### [xtrachain](https://github.com/Roaphy/xtrachain) — XtraBackup chain manager

A Perl CLI and a local web UI that manage Percona XtraBackup **full + incremental
chains** end to end — no hand-written `xtrabackup` flags, no `--prepare` by hand.

| Command | What it does |
| --- | --- |
| `xbm full` / `xbm inc` | build a chain, or let the scheduler take an increment every 15 minutes |
| `xbm verify` | check that every increment continues the previous LSN and nothing is marked failed |
| `xbm prepare` | apply the log of a chain in the correct order |
| `xbm restore --at '2026-12-04 20:30'` | stage, prepare, check the LSN, keep the old datadir aside, copy back |
| `xbm prune --keep 3` | retention that never drops the newest chain |
| `xbm gui` | the same, from a browser on `127.0.0.1:8765` |

Highlights:

- **Validate** proves a chain is restorable on a *copy*, so the live chain keeps accepting increments.
- **Point in time** restore picks the nearest backup to a moment; a tie goes to the *earlier* backup.
- The MySQL password is stored AES‑256 encrypted, keyed from a separate `0600` key file.
- Core Perl only — no CPAN, no Node, no build step.

```bash
git clone https://github.com/Roaphy/xtrachain.git
cd xtrachain
xbm gui    # http://127.0.0.1:8765
```

---

## What we are after

| Goal | How we get there |
| --- | --- |
| Simplify database operations | one command instead of a page of `xtrabackup` flags |
| Improve reliability and performance | staged prepare, explicit LSN checks, verification before anything is overwritten |
| Share reusable automation | small readable tools that run on a plain, locked-down server |

---

## Contributing

Issues and pull requests are welcome on any repository here. Keep a change small,
say which failure it prevents, and say what you tested it against (distribution,
MySQL version, XtraBackup version).

## Licence

MIT — see [LICENSE](LICENSE).
