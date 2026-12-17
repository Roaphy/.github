# Contributing to Roaphy projects

Thank you for your interest. Roaphy repositories hold small, self-hosted
database tools and reproducible benchmark notes.

## Before you start

- For a bug, open an issue with the bug report form.
- For a question or an idea, start a Discussion in the relevant repository.
- For a security problem, do not open a public issue. Follow
  [`SECURITY.md`](SECURITY.md).
- For a large change, open an issue or a Discussion first so we can agree on
  the scope.

## Making a change

1. Fork the repository and create a branch from `main`.
2. Keep the change small and focused. One problem per pull request.
3. Follow the existing Go style. For Go changes, run `gofmt`, `go vet ./...`,
   `go test ./...` and `go build ./...`.
4. Update the documentation and `CHANGELOG.md` when behavior changes.
5. Do not commit secrets, credentials, private keys or real customer data.
6. Open a pull request and describe the failure it prevents, what you tested,
   and the distribution and database version you used.

## Commit and pull request style

- Use clear, short commit messages. Explain why, not only what.
- Keep the pull request description short and specific.
- Link the issue or Discussion when one exists.
- Be ready to make small review changes.

## Licence

By contributing, you agree that your contributions are licensed under the MIT
License.
