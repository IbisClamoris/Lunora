# Lunora Cloud Backup

## Product decision

Lunora uses device-local SQLite as its source of truth. Cloud providers store versioned backup archives only; they do not host a live database and do not participate in continuous synchronization.

Supported provider targets:
- Google Drive
- Dropbox
- Microsoft OneDrive
- MEGA

Users may connect multiple accounts, including multiple accounts from the same provider. A backup can be uploaded to one or more selected destinations. Restore downloads an archive, validates it, and only then hands it to the existing restore pipeline.

## Backup archive

Use a versioned archive rather than uploading the raw SQLite file:
- `manifest.json`: archive format version, database schema version, creation timestamp, source platform, file inventory and SHA-256 checksums.
- SQLite database snapshot, created after a WAL checkpoint and with the database closed.
- App-owned user files that are required to restore the user's content.
- Encryption envelope metadata.

The current archive writer uses the archive package's WinZip AES-256 (AE-1) password-protected ZIP implementation. File contents are encrypted; ZIP entry names, sizes and directory structure remain visible to a cloud provider. The password is supplied only for archive creation and is never persisted. Before production cloud upload, add a privacy review and consider an outer authenticated-encryption envelope if hiding file names and metadata is required. Never invent or silently rotate a user's recovery password.

## Restore safety

1. Download to a temporary file.
2. Verify archive format, authentication tag and all file checksums.
3. Validate the SQLite database and supported schema version.
4. Create a safety backup of the current local database.
5. Restore atomically, retaining rollback capability.
6. Never delete the remote backup as part of restore.

A backup from a newer unsupported schema must be rejected with a clear message, not partially restored.

## Provider architecture

Each provider adapter implements the same operations: authorize, list backups, upload, download, delete, revoke/disconnect and refresh credentials. Provider tokens are stored in the OS secure credential store, never in SQLite, settings JSON, logs or source control.

OAuth is performed by Lunora as a public desktop/mobile client using PKCE where supported. Request the narrowest app-folder/file scopes possible. Each connected account has a stable local ID, provider, display name, provider account ID, status and secure-token reference.

Provider-specific constraints:
- Google Drive: use Drive API app-data or a dedicated Lunora folder; confirm OAuth verification and Windows/Android redirect configuration.
- Dropbox: use OAuth 2.0 Authorization Code + PKCE, offline access and app-folder access.
- OneDrive: use Microsoft identity platform authorization code + PKCE and Microsoft Graph app-folder access.
- MEGA: implement only after validating the supported SDK/API, licensing, Windows and Android compatibility, and account-security behavior.

## Current implementation status\n\n- Added a password-protected `.lunora` archive writer with streaming file hashing and ZIP AES-256 encryption.\n- The archive includes the SQLite snapshot, app attachments, covers and a manifest.\n- Archive restore/import, password confirmation UI, cross-device round-trip tests and provider upload are not implemented yet.\n\n## Rollout

1. Establish the shared archive format and provider adapter contract.
2. Implement and test Google Drive, Dropbox and OneDrive adapters independently on Windows and Android.
3. Validate MEGA separately before exposing it as supported.
4. Add account management UI, multi-destination backup, backup listing and restore.
5. Add scheduled local backup and optional upload policy after manual backup/restore is reliable.

## Explicit non-goals

- No cloud-hosted copy of the live SQLite database.
- No continuous sync, merge engine or conflict resolution in this feature.
- No mandatory Lunora account or Lunora-operated storage server.
- No provider password collection by Lunora.
