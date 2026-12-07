# Snotee BYOC storage

Snotee follows a local-first, Bring Your Own Cloud (BYOC) model. It does not require a Snotee account, central database, or Snotee-hosted file storage.

## Current implementation status

The first BYOC milestone supports a user-configured WebDAV endpoint (including Nextcloud and ownCloud) for manual encrypted notebook backup and restore.

- Notes continue to be written to the device-local SQLite database and local files.
- WebDAV credentials are stored with the operating system's secure-storage facility.
- The notebook archive is encrypted with the existing PBKDF2-HMAC-SHA256 and AES-256-GCM transfer format before upload.
- The remote backup path defaults to Snotee/snotee-vault.snote.
- Restore imports notes as copies. It does not overwrite existing local notes.
- Snotee does not operate a relay, account service, database, or storage bucket.

**This milestone is encrypted cloud backup/restore, not automatic cross-device synchronization.** Do not describe it as live sync until the sync journal, stable cross-device identities, conflict handling, and multi-device integration tests are implemented.

## Nextcloud setup

1. In Nextcloud, create a dedicated app password for Snotee. Do not use the account's primary password.
2. Open Settings → Local Backups → Your Cloud Storage in Snotee.
3. Enter the WebDAV URL. A common Nextcloud URL shape is https://HOST/remote.php/dav/files/USERNAME/.
4. Enter the Nextcloud username and generated app password.
5. Keep the folder name as Snotee, then select Connect storage.
6. Enter a separate notebook encryption password when uploading or restoring. Use the same password on devices that need to read the same backup.
7. Keep an independent backup. Test restoration before deleting the original notebook.

## Security notes

- Use HTTPS for remote WebDAV servers. HTTP is accepted only for localhost development.
- Use a provider-generated app password and revoke it from the provider when disconnecting or losing a device.
- The notebook archive is encrypted before upload. The cloud provider can still observe account identity, request timing, approximate file size, and the configured folder/file names.
- The notebook encryption password is not stored by Snotee and cannot be recovered by Snotee.
- WebDAV credentials are stored in platform secure storage, not in the Snotee notes database.
- Browser builds may be blocked by provider CORS policy. Native Android and desktop clients are the initial target for WebDAV testing.

## Synchronization roadmap

Automatic multi-device sync requires more than uploading a backup file. The planned work is:

1. Introduce a durable local change journal for notes, pages, strokes, attachments, and deletions.
2. Assign stable vault and device identifiers without a Snotee account.
3. Add remote revision manifests, hashes, and conditional writes/ETag checks.
4. Merge non-conflicting operations and preserve conflict copies for concurrent edits.
5. Resume interrupted uploads and downloads safely.
6. Test offline edits from multiple devices, app restarts, revoked credentials, quota failures, and large notebooks.
7. Add provider adapters for Google Drive, Dropbox, and OneDrive after the WebDAV protocol is stable.

A shared folder on a provider is the rendezvous point for devices. Snotee must never silently overwrite a newer remote revision.
