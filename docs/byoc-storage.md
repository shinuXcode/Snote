# Snotee BYOC storage and synchronization

Snotee is local-first. It does not require a Snotee account, central database, relay server, or Snotee-hosted file storage. Notes remain on the device until the user connects storage.

## Supported storage adapters

| Provider | Storage location | Authentication |
|---|---|---|
| Nextcloud / ownCloud / compatible WebDAV | User-selected WebDAV folder | Provider app password over HTTPS |
| Google Drive | App-specific appDataFolder | OAuth access token with drive.appdata |
| Dropbox | App folder /Snotee | OAuth access token with content and metadata scopes |
| Microsoft OneDrive | App-specific approot | Microsoft Graph delegated Files.ReadWrite token |

Google Drive, Dropbox and OneDrive currently use access tokens pasted by the user into the app's secure settings. Snotee does not yet provide a built-in OAuth authorization-code/PKCE browser flow or refresh-token renewal. Access tokens expire and must be replaced. Do not paste a provider's primary password.

## Encryption and data flow

- Note snapshots are encrypted locally with the existing PBKDF2-HMAC-SHA256 key derivation and AES-256-GCM archive format.
- The shared manifest contains note IDs, hashes, revision file paths, timestamps and device identifiers, but not note titles or note contents.
- Provider credentials and the optional remembered sync password are stored through the platform secure-storage facility.
- The cloud provider can still observe account identity, request timing, approximate object sizes, and object names.
- Each note is stored as an immutable, content-addressed encrypted snapshot. Previous versions are retained in the manifest history.

## Cross-device sync behavior

1. The app compares the local note fingerprint with the shared manifest.
2. New local notes are uploaded as encrypted snapshots.
3. Remote-only notes are imported with their stable note and folder IDs.
4. If only the remote device changed a note, the local note is updated after the archive validates.
5. If only the local device changed a note, a new immutable revision is uploaded.
6. If both devices changed the same note since their common baseline, Snotee imports the remote revision as a clearly labelled conflict copy and preserves the local note. The cloud manifest retains both revisions.
7. The shared manifest is written using provider revision checks (ETag / Dropbox revision) to reject stale writers. If a provider does not return a revision, Snotee fails closed rather than silently overwriting the manifest.

This is conflict preservation, not collaborative stroke-level merging. Two conflicting edits are retained as separate notes for the user to review and reconcile.

## Automatic sync

Automatic sync is opt-in. It runs after note saves, when the notebook opens, and when the editor resumes, provided that:
- A provider is connected.
- The user enabled automatic sync.
- The user explicitly chose to remember the notebook encryption password in device secure storage.
- The provider access token or WebDAV app password remains valid and network access is available.

If a token expires, automatic sync pauses until the token is replaced. The encryption password is never sent to the provider.

## Deletions and folder metadata

Note deletions are synchronized as tombstones. A remote deletion is applied only if the local note still matches the last synchronized baseline; a locally edited note is preserved and published instead. A local deletion that races with a remote edit preserves the remote version as a recovery copy.

Ancestor folder metadata (name, parent, color, icon, order and favorite state) is included in note fingerprints and travels with note snapshots. Renaming, recoloring or reordering a folder that contains notes therefore publishes updated snapshots on the next sync. Empty folders with no notes are not independently synchronized yet.

## Nextcloud real-server integration test

The BYOC Nextcloud Integration GitHub Actions workflow starts an ephemeral Nextcloud container and exercises:
- Authenticated WebDAV PROPFIND.
- Directory creation and upload.
- Download and ETag retrieval.
- Conditional update using the current ETag.
- Rejection of a stale writer with HTTP 412.

This verifies protocol behavior against a real Nextcloud server in CI. It does not replace testing against a user's own Nextcloud host or testing two physical devices.

The Flutter sync-engine integration test also creates two independent SQLite databases and shares one revision-aware in-memory cloud store between them. It verifies first-device upload, second-device import with stable note IDs, one-sided remote update, and simultaneous edits that produce a retained conflict copy. This is a deterministic two-device simulation, not a physical-device network test.

## Nextcloud setup

1. Create a dedicated Nextcloud app password for Snotee.
2. Open Settings → Local Backups → Your Cloud Storage.
3. Choose Nextcloud / ownCloud / WebDAV.
4. Enter a URL such as https://HOST/remote.php/dav/files/USERNAME/.
5. Enter the username and app password, then connect.
6. Use the same notebook encryption password on each device.
7. Run Sync now once on each device. Enable automatic sync only if you choose to store the encryption password securely on that device.

## Important safety notes

- Use HTTPS for remote WebDAV servers. HTTP is accepted only for localhost integration testing.
- Keep an independent backup before first sync.
- Test restoration before deleting original notebooks.
- Conflict copies are intentionally retained. Review them and remove duplicates only after confirming the content.
- Disconnecting a provider removes saved credentials from that device; it does not delete remote backups or local notes.
- Snotee has not undergone an independent security audit. Provider terms, quotas, retention and account security are controlled by the selected provider.
