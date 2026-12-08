# Snotee Privacy and Data Ownership

This document describes the intended data flow for the current Snotee local-first release and its first BYOC WebDAV milestone. Check the installed version and release notes because behavior can change between releases.

## No Snotee account

Snotee does not require a Snotee account, login, central user database or Snotee-hosted notebook storage. Core note data is stored in the app's local SQLite database and platform-local files.

## Local-first use

- Notes are created and edited locally.
- Internet access is not required for ordinary local note editing.
- Users can export notebooks and encrypted backups.
- Keep an independent backup and test restoration before deleting source data.

## Bring Your Own Cloud (BYOC)

When a user explicitly configures a WebDAV provider, Snotee can upload a manually requested encrypted notebook backup to that user's server.

- The user chooses the provider and owns the provider account.
- The app uses a provider-generated app password rather than asking for the provider's primary password.
- WebDAV credentials are stored through the platform secure-storage plugin.
- Notebook archives use PBKDF2-HMAC-SHA256 and AES-256-GCM before upload.
- The notebook encryption password is entered by the user and is not recoverable by Snotee.
- Restore imports notes as copies to avoid silently replacing existing local notes.
- The current BYOC milestone is manual backup/restore, not automatic live sync.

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
