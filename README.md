# Snotee

Open-source, offline-first handwriting and rich-text notes for Android, iOS, Windows, macOS, Linux and Web.

**Current main promotion target:** Snotee 2.0.0 (build 97).

## Repository

- `app/` — Flutter client and local SQLite/file storage
- `website/` — multipage product showcase and downloads
- `.github/workflows/` — CI, beta and release automation
- `docs/byoc-storage.md` — Bring Your Own Cloud architecture and setup
- `CONTRIBUTING.md` — contribution guidance
- `SECURITY.md` — private vulnerability reporting
- `docs/privacy.md` — data handling and privacy model

## Privacy and storage

Snotee is local-first. Notes are written to device-local SQLite and local files. No Snotee account, central database, hosted sync server, or Snotee-owned storage bucket is required.

### Bring Your Own Cloud (BYOC)

The first BYOC milestone adds user-configured WebDAV storage for Nextcloud, ownCloud and compatible servers. The app can upload and restore a manually initiated encrypted notebook backup. The archive uses the existing PBKDF2-HMAC-SHA256 key derivation and AES-256-GCM authenticated encryption. WebDAV credentials are stored using the platform secure-storage facility.

**BYOC sync milestone:** The app now includes encrypted per-note snapshots, revision-checked cloud manifests, conflict-copy preservation, opt-in automatic sync, and storage adapters for WebDAV, Google Drive, Dropbox and OneDrive. Provider OAuth access tokens are currently entered manually and must be refreshed when they expire. Conflicts are preserved as separate notes rather than merged stroke-by-stroke; see `docs/byoc-storage.md` for exact behavior and remaining limitations.

The user chooses and pays for their own storage provider. Snotee does not proxy or host notebook files. Provider accounts, quotas, API terms and availability are controlled by the provider.

## Local setup

    cd app
    flutter pub get
    flutter run

For the showcase website:

    cd website
    npm install
    npm run typecheck
    npm run build

## Verification

    cd app
    dart format --output=none --set-exit-if-changed lib test
    flutter analyze
    flutter test

A feature is only described as verified after the corresponding CI checks and real-device tests pass. WebDAV unit tests use a mocked HTTP client; they do not replace tests against a real Nextcloud/ownCloud server.

## Release

The release workflow builds Android, Windows, Linux, macOS, iOS (unsigned) and Web artifacts. Check the release notes and platform-specific signing status before installing.

## License

MIT. See `LICENSE`.
