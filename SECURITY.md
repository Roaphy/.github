# Security policy

This is the default security policy for Roaphy repositories. Repositories with
their own `SECURITY.md` (for example xtrachain and mongoscoop) use that policy
instead.

## Supported versions

Security fixes go into the latest release of each project. Older releases are
not supported and do not receive backports.

## Reporting a vulnerability

**Do not open a public issue, Discussion or pull request for a security
problem.**

Use GitHub private vulnerability reporting in the affected repository:

- Open the repository's **Security** tab and click **Report a vulnerability**.
- Or go to `https://github.com/Roaphy/<repository>/security/advisories/new`.

That opens a private advisory that only the maintainer can see. If you are not
sure which repository is affected, use the
[shared Roaphy advisory form](https://github.com/Roaphy/.github/security/advisories/new)
and say so in the report.

Please include:

- the project and version;
- the operating system and database or tool versions;
- what an attacker can do and what access they need;
- the smallest reproduction you have: request, command, config keys or log line;
- any suggested fix or mitigation.

Remove passwords, tokens, private keys and real customer data from the report.

## What to expect

You can expect an acknowledgement within a few days, an assessment of whether
the report is in scope, and a release note that credits you unless you ask
otherwise. Please give us a reasonable time to fix the problem before you
disclose it publicly.

## Scope

In scope:

- source code, scripts, packaging files and workflows in Roaphy repositories;
- authentication, sessions, password storage and access checks;
- backup, restore and export integrity;
- release artifacts and build provenance.

Out of scope:

- problems that need root or the service account already;
- a web UI deliberately exposed to the internet without TLS, a VPN or an SSH
  tunnel;
- reports about third-party services or dependencies that are already public
  and fixed upstream.

## Safe harbour

We will not pursue legal action against researchers who act in good faith,
avoid privacy violations and data destruction, and give us reasonable time to
respond before public disclosure.
