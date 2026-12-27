# Security policy

This is the default security policy for Roaphy repositories. Individual
repositories with a tool-specific security model (for example network exposure
or TLS rules, or release verification and provenance rules) may include their
own `SECURITY.md`. The local file takes precedence over this one.

## Reporting a vulnerability

**Use GitHub Private Vulnerability Reporting only.** Do not open a public
issue, Discussion, or pull request for a security problem. Do not send reports
by email.

- Open the affected repository's **Security** tab and click **Report a vulnerability**.
- Or open `https://github.com/Roaphy/<repository>/security/advisories/new`.
- If you are unsure which repository is affected, use the
  [shared Roaphy private advisory form](https://github.com/Roaphy/.github/security/advisories/new)
  and name the project in the report.

GitHub Private Vulnerability Reporting keeps the report private between you and
the maintainers. Include:

- the project and version;
- the operating system, database, and tool versions;
- what an attacker can do and what access is needed;
- the smallest reproduction you have: request, command, config keys, or log line;
- any suggested fix or mitigation.

Remove passwords, tokens, private keys, connection strings, and customer data
from the report.

## Supported versions

Security fixes go into the latest release of each project. Older releases are
not supported and do not receive backports unless a repository policy says
otherwise.

## What to expect

You can expect an acknowledgement within a few days, an assessment of whether
the report is in scope, and a release note that credits you unless you ask
otherwise. Please allow reasonable time for a fix before public disclosure.

## Scope

In scope:

- source code, scripts, packaging files, templates, and workflows in Roaphy repositories;
- authentication, sessions, password storage, and access checks;
- backup, restore, and export integrity;
- release artifacts, checksums, and build provenance.

Out of scope:

- problems that require root or the database service account already;
- a web UI or API deliberately exposed to the internet without TLS, a VPN, or an SSH tunnel;
- reports about third-party services or dependencies that are already public and fixed upstream.

## Safe harbour

We will not pursue legal action against researchers who act in good faith,
avoid privacy violations and data destruction, and give us reasonable time to
respond before public disclosure.
