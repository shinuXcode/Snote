# Snotee Flutter app

Snotee is a local-first notebook. Notes, folders, settings and attachments stay on this device unless you explicitly export or connect user-owned storage. There is no Snotee account, login, signup, remote database or Snotee-hosted cloud service.

## Run locally

    flutter pub get
    flutter run

## Supported targets

Android, iOS, macOS, Windows, Linux and Web. Provider integration behavior can vary by platform; browser WebDAV access may be restricted by provider CORS policies.

## Storage

The app uses local SQLite metadata and platform-local file storage. Use the encrypted notebook backup/restore flow to create portable copies.

### BYOC multi-device sync

Open Local Backups → Your Cloud Storage to connect Nextcloud/ownCloud/WebDAV, Google Drive, Dropbox or OneDrive. The app encrypts note snapshots before upload, keeps stable note IDs, checks provider revisions and preserves simultaneous edits as conflict copies. Note deletions are propagated as tombstones.

Automatic sync is opt-in and requires choosing to store the notebook encryption password in device secure storage. Google Drive, Dropbox and OneDrive currently require a manually supplied OAuth access token; built-in OAuth sign-in and token refresh are not included. Conflict copies are not collaborative stroke-level merges. See `../docs/byoc-storage.md` for provider scopes, setup and exact behavior.

## Release builds

Platform workflows generate native project files and release artifacts in GitHub Actions. iOS CI builds are unsigned; App Store distribution requires Apple signing.
