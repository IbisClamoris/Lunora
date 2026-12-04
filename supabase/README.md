# Lunora Cloud Sync

This directory contains the Supabase database foundation for cross-device sync.

## Data model

`public.sync_records` stores one JSON record per (account, entity type, local record ID).
The local SQLite database remains the offline-first working database. Cloud rows are
not SQLite database-file backups.

- `owner_id` is bound to the authenticated Supabase user and protected by RLS.
- `entity_type` identifies the SQLite table/module.
- `record_id` preserves the existing local primary key.
- `payload` stores the row fields as JSON.
- `client_updated_at` preserves the originating device's record timestamp.
- `updated_at` is the server cursor timestamp.
- `revision` is incremented by the database on updates.
- `deleted_at` is a tombstone; normal sync must not hard-delete rows.
- `device_id` is diagnostic metadata only, not an authorization boundary.

## Initial rollout requirements

1. Configure Supabase Auth and email/password (or magic-link) sign-in.
2. Apply the migration in the Supabase SQL Editor or through Supabase CLI.
3. Configure the Flutter client with the project URL and publishable key using
   build-time defines. Never embed a secret/service-role key.
4. Keep local SQLite as the source of truth until initial import has been verified.
5. On first sign-in, upload local rows without deleting or overwriting cloud rows.
6. Reconcile conflicts using server revision plus client timestamp; preserve tombstones.
7. Keep device-only preferences and local file paths out of shared sync payloads.
8. Add binary attachment synchronization through Supabase Storage separately.

## Important

The migration intentionally creates only the generic sync envelope. It does not
automatically sync application tables yet. Each entity needs an explicit serializer,
dependency ordering, and round-trip tests before it is enabled.
