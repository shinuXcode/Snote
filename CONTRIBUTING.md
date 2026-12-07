# Contributing to Snotee

Thanks for considering a contribution.

## Before opening a pull request

1. Search existing issues and pull requests.
2. For bugs, include the Snotee version, platform, device class, reproduction steps, and sanitized logs.
3. Never attach private notebooks, personal PDFs, passwords, access tokens, or unredacted account information.
4. Keep changes focused and add tests for behavior changes.

## Local development

    cd app
    flutter pub get
    dart format --output=none --set-exit-if-changed lib test
    flutter analyze
    flutter test

For the showcase website:

    cd website
    npm ci
    npm run typecheck
    npm run build

## Pull requests

- Explain the user-visible behavior and relevant design decisions.
- List platforms tested and platforms not tested.
- Include screenshots for UI changes, using fictional/demo data.
- Do not claim a build or feature is verified unless the corresponding checks passed.

## Security reports

Do not publish exploitable vulnerabilities, private data exposure, credential leaks, or authentication bypass details in public issues. Until a dedicated private security contact is published, use GitHub's private vulnerability reporting for this repository where available.

## License

By contributing, you agree that your contributions are submitted under the repository's MIT License.
