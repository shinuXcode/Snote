# Snotee Privacy and Data Ownership

This document describes the intended data flow for the current Snotee local-first release and its BYOC synchronization milestone. Check the installed version and release notes because behavior can change between releases.

## No Snotee account

Snotee does not require a Snotee account, login, central user database or Snotee-hosted notebook storage. Core note data is stored in the app's local SQLite database and platform-local files.

## Local-first use

- Notes are created and edited locally.
- Internet access is not required for ordinary local note editing.
- Users can export notebooks and encrypted backups.
- Keep an independent backup and test restoration before deleting source data.

## Bring Your Own Cloud (BYOC)

When a user explicitly configures user-owned storage, Snotee can synchronize encrypted note snapshots with Nextcloud/ownCloud/WebDAV, Google Drive, Dropbox or Microsoft OneDrive.

- The user chooses the provider and owns the provider account.
- WebDAV uses a provider-generated app password; Google Drive, Dropbox and OneDrive use OAuth access tokens.
- Provider credentials and optional remembered sync passwords are stored through the platform secure-storage plugin.
- Note snapshots use PBKDF2-HMAC-SHA256 and AES-256-GCM before upload.
- The shared manifest contains note IDs, hashes, revision paths, timestamps and device IDs, but not note titles or note content.
- Automatic sync is opt-in and runs after note saves and app open/resume when the user has chosen secure password storage.
- Simultaneous edits are preserved as separate conflict copies; Snotee does not perform collaborative stroke-level merging.
- Note deletions are represented by tombstones. Previous encrypted snapshots are retained as recovery history.
- Google Drive, Dropbox and OneDrive currently require manually supplied OAuth access tokens. Built-in sign-in and refresh-token renewal are not included, so tokens may need replacing when they expire.

## Information visible to the storage provider

Encryption protects the archive contents, but the provider may still see:
- The provider account used to connect.
- The configured folder and backup file names.
- Approximate archive size.
- Upload/download times and network metadata.

## Device and account security

- Anyone with access to an unlocked device may be able to access locally stored notes.
- Protect the device with its operating-system security features.
- Use a unique, strong notebook encryption password.
- Revoke a provider app password if a device is lost or the connection should no longer be trusted.
- Disconnecting a provider removes saved credentials from that device; it does not delete remote backups or local notes.

## No blanket security guarantee

Open source and encryption are useful controls, not proof that software is vulnerability-free. Snotee has not been independently security-audited. Provider terms, quotas, retention, availability and account security are controlled by the selected provider.
