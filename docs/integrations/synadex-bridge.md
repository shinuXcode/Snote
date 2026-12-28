# Snotee ↔ Synadex Bridge v1

## Purpose and boundary

The bridge is a local, versioned app-to-app integration. It does not use a Snotee account, hosted backend, or direct access to Snotee's private SQLite database.

Native Snotee receives snotee://bridge/v1/... requests and returns a small callback to synadex://bridge/v1/result. For bulk note content, it uses Snotee's encrypted .snote notebook-transfer format and the operating system's file-sharing/picker flow. Note text, PDF bytes, attachments and handwriting are never placed in callback URLs.

The app_links plugin supports custom-scheme reception on Android, iOS, Windows, macOS and Linux. Custom schemes are not supported on Web/PWA. It must be initialized early to capture cold-start links. See https://pub.dev/packages/app_links.

## Supported actions

| Action | Purpose | User approval |
|---|---|---|
| connect | Save the user's decision to allow Synadex hand-offs | First connection |
| capabilities | Return supported API actions and limits | No private data; no prompt |
| list-notes | Return a page of note metadata | Every request |
| search-notes | Search note titles and return matching metadata | Every request |
| get-note | Return note metadata and attachment descriptors | Every request |
| create-note | Create a blank note and return its stable ID | Every request |
| open-note | Open a known note ID | Every request |
| export-note | Create an encrypted one-note .snote package and open the OS share sheet | Every request + package password |
| import-package | Ask the user to select an encrypted .snote file and import it as copies | Every request + package password |

No command can delete a note, change note contents, search note bodies, read raw note content, access arbitrary paths, run SQL, or access BYOC tokens. Note edits remain inside Snotee.

## Request envelope

All requests use:

~~~text
snotee://bridge/v1/<action>?client=synadex&state=<nonce>&callback=synadex%3A%2F%2Fbridge%2Fv1%2Fresult
~~~

Required values:

- client=synadex
- state: fresh cryptographically random URL-safe value, 16–128 characters.
- callback: exactly synadex://bridge/v1/result.
- Parameters are URI encoded. Repeated or unknown parameters are rejected.
- Maximum incoming URI length: 4096 characters.

### Connect

~~~text
snotee://bridge/v1/connect?client=synadex&state=0123456789abcdef&callback=synadex%3A%2F%2Fbridge%2Fv1%2Fresult
~~~

### Capabilities

~~~text
snotee://bridge/v1/capabilities?client=synadex&state=0123456789abcdef&callback=synadex%3A%2F%2Fbridge%2Fv1%2Fresult
~~~

The capabilities response returns the bridge version, supported actions, title-only search scope, maximum list page size, and the encrypted package transfer mechanism.

### List up to five notes

~~~text
snotee://bridge/v1/list-notes?client=synadex&state=0123456789abcdef&callback=synadex%3A%2F%2Fbridge%2Fv1%2Fresult&limit=5&offset=0
~~~

### Search titles only

~~~text
snotee://bridge/v1/search-notes?client=synadex&state=0123456789abcdef&callback=synadex%3A%2F%2Fbridge%2Fv1%2Fresult&query=Physics&limit=5&offset=0
~~~

Search scope is note title only. It does not search note bodies or OCR text.

### Get details

~~~text
snotee://bridge/v1/get-note?client=synadex&state=0123456789abcdef&callback=synadex%3A%2F%2Fbridge%2Fv1%2Fresult&noteId=<URL-encoded-note-id>
~~~

This returns title, note type, timestamps, version, favorite state, folder ID, page count, content byte count and up to five attachment descriptors. It does not return note content or local file paths.

### Create a blank note

~~~text
snotee://bridge/v1/create-note?client=synadex&state=0123456789abcdef&callback=synadex%3A%2F%2Fbridge%2Fv1%2Fresult&title=Physics%20revision
~~~

### Open an existing note

~~~text
snotee://bridge/v1/open-note?client=synadex&state=0123456789abcdef&callback=synadex%3A%2F%2Fbridge%2Fv1%2Fresult&noteId=<URL-encoded-note-id>
~~~

### Export an encrypted note package

~~~text
snotee://bridge/v1/export-note?client=synadex&state=0123456789abcdef&callback=synadex%3A%2F%2Fbridge%2Fv1%2Fresult&noteId=<URL-encoded-note-id>
~~~

Snotee asks for confirmation and a password, then opens the native share sheet with a .snote file on Android, iOS, macOS and Windows. On Linux, where share_plus does not support file sharing, Snotee opens a Save File dialog so the user can manually pass the saved package to Synadex. The user supplies the same password separately inside the receiving app. The bridge never places the password in a URL or callback. In-memory hand-off is limited to an estimated 64 MiB; larger notes should use Snotee's normal encrypted file export.

### Import a .snote package

~~~text
snotee://bridge/v1/import-package?client=synadex&state=0123456789abcdef&callback=synadex%3A%2F%2Fbridge%2Fv1%2Fresult
~~~

Snotee asks for confirmation, opens its file picker, asks for the package password, and imports the package as new copies. It does not overwrite existing notes. Android can also receive the package through the system share sheet using MIME application/vnd.snotee.notebook.

## Callback envelope

Snotee launches synadex://bridge/v1/result with:

- client=snotee
- action: the action being completed.
- status: connected, ok, denied, not-connected, created, opened, not-found, imported, share-sheet-closed, file-saved, cancelled, too-large, payload-too-large, or error.
- state: exact request state. Synadex must compare it with its outstanding request before accepting the result.
- bridgeVersion=1
- snoteeVersion: actual running version; do not hard-code.
- noteId: present where relevant.
- reason: short safe explanation when relevant.
- dataEncoding=base64url-json and data=<base64url JSON> when a small metadata payload is returned.

Decode data using Base64 URL decoding, then UTF-8 and JSON. Metadata responses are capped at five list items and a 3500-character encoded payload. List/search responses contain items, limit, offset, hasMore, nextOffset and searchScope. Search scope is title. get-note returns a note object with the metadata described above; the content body and file paths are deliberately omitted.

A share-sheet-closed callback means the OS share sheet closed. It does not prove Synadex was selected or that it imported the package.

## Encrypted .snote transfer format

The full-content exchange path uses Snotee's snote-encrypted-archive-v1 JSON envelope:

~~~json
{
  "format": "snote-encrypted-archive-v1",
  "kdf": "pbkdf2-hmac-sha256",
  "iterations": 180000,
  "cipher": "aes-256-gcm",
  "salt": "<base64 16-byte salt>",
  "nonce": "<base64 12-byte nonce>",
  "mac": "<base64 16-byte authentication tag>",
  "ciphertext": "<base64 encrypted ZIP bytes>"
}
~~~

The key is PBKDF2-HMAC-SHA256, 180,000 iterations, with a 256-bit output. The ciphertext uses AES-256-GCM authenticated encryption. The password is requested on-device and is never sent in a URL or saved by the bridge.

After decryption, the ZIP contains manifest.json, optional attachments/<id>.bin files, and optional covers/<id>.bin files. The manifest is version 4 (snote-notebook-v4) and contains folders, note metadata, contentJson, attachment descriptors and folder-cover descriptors. Editor page arrays/strokes and rich-text deltas live inside each note's contentJson. PDF, image and file attachments are carried as binary archive entries. Synadex must preserve unknown JSON fields when reading and re-writing package content.

When Snotee imports a package from Synadex, it creates new note and attachment IDs. Existing notes are not overwritten; internal asset references are remapped.

### System file hand-off

- Snotee export uses the OS share sheet with MIME application/vnd.snotee.notebook and extension .snote on supported platforms; Linux saves the package using a native Save File dialog.
- Android Snotee can receive that MIME type through the system share sheet and asks the user before importing.
- Other platforms can invoke import-package so Snotee opens its file picker. Do not assume every platform has a configured share extension.

## Security model

1. Incoming links are untrusted. A custom URL scheme can be claimed by another installed app.
2. The client=synadex query parameter is not proof of caller identity.
3. Snotee requests user approval before storing the connection and before every private metadata or note action.
4. The package password is entered inside Snotee. Never put it in a URL, callback, log, or Synadex's persistent settings.
5. The callback carries request state for correlation, not authentication. Another app can claim the callback scheme.
6. Do not put note bodies, handwriting, PDF bytes, attachments, local file paths, or BYOC credentials in callback URLs.
7. Snotee never exposes its SQLite database path or local attachment paths.

Custom URL schemes alone are insufficient for cryptographic app identity. The user must verify the app in the OS chooser and approve every action.

## Platform behavior

| Platform | Snotee hand-off |
|---|---|
| Android | snotee:// intent receiver; .snote packages can arrive by system share sheet. |
| iOS | Custom URL receiver; use import-package to select a file unless a share extension is separately integrated. |
| Windows | Custom URL receiver plus per-user protocol registration script from the release bundle. |
| macOS | Custom URL receiver registered in the generated app Info.plist. |
| Linux | Custom URL receiver plus included per-user desktop handler installer; export saves a .snote file instead of using the unsupported share_plus file share. |
| Web/PWA | Cannot receive a native custom scheme as an installed app. Synadex must offer a browser/manual fallback. |

Snotee does not scan the device for Synadex. Synadex starts the hand-off from a user action by launching the Snotee URL and must handle launch failure.

## Synadex client responsibilities

- Register the synadex://bridge/v1/result callback scheme on native targets.
- Generate a new cryptographically random state for each request.
- Attempt launchUrl from a user gesture; show an install/manual fallback if no native handler opens.
- Do not gate on canLaunchUrl alone; it can return false when OS package-visibility queries are missing.
- On Android, declare a queries VIEW intent for the snotee scheme only if using canLaunchUrl.
- On iOS, add snotee to LSApplicationQueriesSchemes only if using canLaunchUrl.
- Parse callback status and state; decode data only after the state matches.
- To import a Snotee export, accept MIME application/vnd.snotee.notebook, preserve the .snote extension, prompt for the password, decrypt, and parse the archive as documented above.
- To send a package to Snotee, launch import-package and let Snotee's file picker select it, or share it with Snotee on Android.

Synadex's source repository was not modified by this Snotee-side change. This file is the implementable contract for its matching adapter.
