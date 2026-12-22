# Safe updates
## Implemented
Update Center offers an encrypted export before opening a newer release. The user chooses a password and destination; cancel or export failure stops this path. The release page can also be opened independently. Export covers visible notes, folders and available attachments, not necessarily trash, settings or every device secret. Keep a separate backup and password. Legacy sync tables are retained on upgrade.

## Release gates (not yet implemented)
- Keep Android applicationId and signing certificate identical to the installed release; increment versionCode. Never uninstall to upgrade. Verify signing continuity in CI before publishing; do not publish debug-signed APKs as upgrades.
- Publish immutable release assets and checksums, and a signed manifest with version, build, platform and compatible schema range. Validate before offering an installer; do not trust a checksum from the same untrusted source as the binary.
- Implement platform-specific installers with user consent; Android package installer and store policies apply. Web deployments update the app shell, not IndexedDB; preserve origin and database names. Never clear browser storage as an update step.
- Before schema upgrades, quiesce writes, create a consistent backup including database and attachment files (account for SQLite WAL), verify it, then run transactional additive migrations. Do not assume a visible-notes export is a full recovery snapshot.
- Test upgrade from supported old releases with locked notes, folders, trash, PDFs, ink, attachments and settings. Test low disk space, interrupted install/migration, offline startup and recovery. Compare IDs, counts and content hashes. Test restore on a separate installation.
- On migration failure retain the original data and backup; offer recovery, never silently reset. Downgrades require explicit schema compatibility or recovery.
- BYOC is user-owned: do not delete or overwrite remote data during update. Verify sync separately.
- Release only after CI, device upgrade tests and recovery tests pass. Do not claim an update is safe solely because a build passes.
