# Snotee ↔ Synadex Bridge v1

## Purpose

This document is the integration contract for connecting Synadex to an installed Snotee app. It is a local app-to-app control bridge, not a cloud API and not direct access to Snotee's SQLite database.

Snotee stores notes in app-private SQLite and local files. Another app cannot safely assume those paths or open the database. The bridge therefore accepts small, versioned commands through the operating system's URL dispatcher.

## Implemented in Snotee

- Receive `snotee://bridge/v1/...` requests on supported native targets.
- Ask the user to approve the first Synadex connection.
- Store/revoke that connection choice using platform secure storage.
- Require a fresh user confirmation for every note action.
- Support creating a local note and opening a known note ID.
- Return a small result to Synadex through `synadex://bridge/v1/result`.
- Reject unknown actions, unknown clients, malformed state values, duplicate query keys, unsafe callbacks, and extra parameters.

A connection does not grant read access to notes. This version does not export note bodies, attachments, PDF data, ink strokes, or BYOC credentials.

## Request format

Scheme and authority are fixed:

```text
snotee://bridge/v1/<action>?client=synadex&state=<nonce>&callback=synadex%3A%2F%2Fbridge%2Fv1%2Fresult
```

- `client` must be `synadex`.
- `state` must be 16–128 URL-safe ASCII characters. Generate a fresh random value for each request.
- `callback` must be exactly `synadex://bridge/v1/result`.
- Parameters are URI-encoded. Duplicate or unknown parameters are rejected.

### Connect

```text
snotee://bridge/v1/connect?client=synadex&state=0123456789abcdef&callback=synadex%3A%2F%2Fbridge%2Fv1%2Fresult
```

Snotee asks the user once to approve the connection. The approval is stored locally and can be revoked in Snotee Settings → Integrations. The dialog explicitly says the caller only identifies itself as Synadex; the URL scheme is not cryptographic app identity.

### Create a note

Use `/v1/create-note`; optional `title` is limited to 120 characters.

```text
snotee://bridge/v1/create-note?client=synadex&state=0123456789abcdef&callback=synadex%3A%2F%2Fbridge%2Fv1%2Fresult&title=Physics%20revision
```

Snotee checks the saved connection, asks the user to approve this specific creation, creates a local note, and opens it.

### Open an existing note

Use `/v1/open-note` with the Snotee note ID previously obtained from a trusted user-approved flow.

```text
snotee://bridge/v1/open-note?client=synadex&state=0123456789abcdef&callback=synadex%3A%2F%2Fbridge%2Fv1%2Fresult&noteId=<URL-encoded-note-id>
```

Snotee verifies that the note exists and is not in the trash, then asks the user before opening it.

## Callback format

Snotee opens the fixed callback URI with these query parameters:

- `client=snotee`
- `action=connect|create-note|open-note`
- `status=connected|denied|not-connected|created|opened|not-found|error`
- `state=<the exact request state>`
- `bridgeVersion=1`
- `snoteeVersion=3.0.0+98` (current app version; clients must not hard-code it)
- `noteId=<id>` only for successful create/open operations
- `reason=<short safe message>` on supported error responses

Synadex must compare the callback `state` with the request's outstanding state and discard mismatches. State is request correlation, not caller authentication.


## Synadex app-discovery behavior

Snotee does not scan the device for other installed apps. The Synadex user starts the hand-off by choosing Connect Snotee; Synadex tries to launch the `snotee://` request and handles an unavailable-handler result with its install/manual fallback.

Prefer attempting `launchUrl(uri, mode: LaunchMode.externalApplication)` directly from the user's button press and handle `false`/platform errors. Do not disable the connection button solely because `canLaunchUrl` returns false: that check can produce false negatives when the OS package-visibility query is not declared.

If Synadex intentionally uses `canLaunchUrl`:
- Android: add a root-level `<queries>` intent for `ACTION_VIEW` and scheme `snotee` to Synadex's manifest.
- iOS: add `snotee` to Synadex's `LSApplicationQueriesSchemes` array.
- Other platforms: still handle a failed launch; do not assume installation detection is guaranteed.

This means an installed native Snotee can be opened by the operating system. A browser/PWA cannot reliably enumerate or launch an installed native app using the custom scheme.

## Security boundary

1. Treat every incoming URI as untrusted input.
2. Never interpret the `client=synadex` field as proof of app identity. Custom schemes can be claimed by another installed app.
3. Snotee asks before storing the connection and before every note action.
4. Connection state is stored locally in platform secure storage and can be revoked from Snotee Settings.
5. The bridge does not accept delete, update, search, list-all, arbitrary file-path, SQL, or BYOC-token commands.
6. No note body or attachment data is returned in a URI. URI size and operating-system dispatch are not a safe bulk-data transport.
7. A later data-transfer milestone should use explicit, user-initiated export/import or a separately reviewed local file handoff with scoped temporary files and expiry.

## Platform setup

| Platform | Snotee receiver setup |
|---|---|
| Android | Manifest registers the `snotee` scheme with VIEW, DEFAULT and BROWSABLE. |
| iOS | Generated Runner Info.plist registers `snotee`; Flutter's competing deep-link handler is disabled for the app_links receiver. |
| macOS | Generated Runner Info.plist registers `snotee`. |
| Linux | Generated runner is configured for single-instance command-line/open handling; users run the included URL-handler installer after extracting the release. |
| Windows | Generated runner forwards URI activation to the running instance; users run the included per-user PowerShell protocol installer after extracting the release. |
| Web/PWA | Custom-scheme reception is not supported by browsers. Synadex must show a manual/open-app fallback rather than claiming the PWA can reliably detect a native install. |

Native receiver support depends on the generated runner and the release package's protocol registration. Debug and unsigned/test builds need platform-specific URI-dispatch testing.

## Testing

### Android

```sh
adb shell am start -a android.intent.action.VIEW -d 'snotee://bridge/v1/connect?client=synadex&state=0123456789abcdef&callback=synadex%3A%2F%2Fbridge%2Fv1%2Fresult'
```

### Linux

After extracting the release, run `./install-snotee-linux-url-handler.sh` from the bundle directory, then:

```sh
xdg-open 'snotee://bridge/v1/connect?client=synadex&state=0123456789abcdef&callback=synadex%3A%2F%2Fbridge%2Fv1%2Fresult'
```

### Windows

Run `install-snotee-windows-protocol.ps1` from the extracted release directory, then open a `snotee://...` URI from the Run dialog or a browser.

### iOS simulator

```sh
xcrun simctl openurl booted 'snotee://bridge/v1/connect?client=synadex&state=0123456789abcdef&callback=synadex%3A%2F%2Fbridge%2Fv1%2Fresult'
```

## Synadex client responsibilities

- Register `synadex://bridge/v1/result` on native app targets.
- Generate a cryptographically random state value for every request.
- Attempt to open the Snotee URL from a user gesture. If no handler opens, present an install/manual fallback.
- Parse the callback and compare the state before updating its local connection UI.
- Never infer note-content access from a successful connection callback.
- Keep an optional “Open in Snotee” action for notes created through the bridge.

The Synadex-side adapter is a separate implementation and has not been changed by this Snotee repository branch.
