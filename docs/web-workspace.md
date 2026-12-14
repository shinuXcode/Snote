# Snotee Web workspace

The product website remains at `https://snotee.vercel.app/`. The browser notebook is served on the same domain at `/app`; it is the Flutter Snotee application, not a separate React notes database.

## Build and hosting

- The website build runs `website/scripts/build-flutter-web.mjs` before Next.js.
- The script uses Flutter 3.47.3, runs the web SQLite and PDF.js setup commands, builds the existing `app/` Flutter client, and copies the result to `website/public/snotee-web/`.
- The Vercel project uses `website/` as its root directory, so its **Include source files outside the Root Directory** setting must be enabled; otherwise the build cannot read `../app/`.
- If Flutter is already on PATH or `FLUTTER_BIN` is configured, the script reuses it. Otherwise it shallow-clones the pinned Flutter SDK into the build machine's temporary directory.
- The Flutter app is mounted by the Next.js `/app` route. Its static resources are served from the same origin, so the website and notebook share one domain.
- Notes metadata uses the existing web SQLite/IndexedDB factory. Browser attachments use a separate IndexedDB object store; they must not use the in-memory fallback used by unsupported non-IO platforms.
- Browser-local IndexedDB contents are not separately encrypted by Snotee in this milestone; rely on the device/browser profile's protection. BYOC sync snapshots are encrypted with the vault password.

## Data ownership and sync

- No Snotee account, hosted notes database, server-side note storage, or sync proxy is introduced.
- Local browser data remains in that browser profile. It does not automatically appear on another device.
- To move an existing notebook to the browser or another device, connect the same user-owned BYOC provider and run Sync using the same vault password.
- The current BYOC adapters support WebDAV/Nextcloud, Google Drive, Dropbox and OneDrive. Google Drive, Dropbox and OneDrive currently use manually supplied OAuth access tokens; browser authorization-code/PKCE login and refresh-token renewal are not implemented in this milestone.
- WebDAV hosts must permit browser CORS requests from `https://snotee.vercel.app`. The browser cannot bypass a provider's CORS policy, and Snotee does not add a proxy to work around it.
- Use HTTPS and a provider-generated WebDAV app password. Provider quotas and availability remain the provider's responsibility.

## Acceptance checks before calling Web ready

1. Build and load `/app` in a clean browser profile.
2. Create a note, close/reopen the tab, and verify the note and its attachments survive.
3. Import or sync an existing notebook from a second device and verify folders, pages, handwriting, PDFs and attachments.
4. Test offline editing, reconnect, one-sided updates, simultaneous edits, deletion tombstones and conflict copies.
5. Test Chrome/Edge, Firefox and Safari, including tablet touch/stylus behavior where supported.

A successful Flutter web build is not proof of these browser runtime and multi-device acceptance checks. Browser OAuth and provider-specific CORS behavior remain explicit follow-up work.
