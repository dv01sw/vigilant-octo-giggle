# Attachments

This project supports event attachments stored either on the local filesystem or in an S3-compatible object store.

## Overview

Attachments are represented by the `CaseManager.Attachments.Attachment` schema and are currently created as nested data on events.

Relevant modules:

- `CaseManager.Uploads`
- `CaseManager.Attachments`
- `CaseManager.Events.Event`
- `CaseManagerWeb.AttachmentController`

Key behavior:

- Local uploads are stored under `priv/static/uploads`.
- S3 uploads are uploaded directly from the browser using a presigned `PUT` URL.
- Attachments are always served through authenticated app routes, not by exposing the bucket publicly.
- Image attachments can get generated variants: `thumb`, `medium`, and `large`.

## Local Storage

If S3 is not configured, uploads fall back to local storage automatically.

Local files are written to:

```text
priv/static/uploads
```

The persisted attachment `path` is normalized to stay under `uploads/...`. Path traversal and absolute paths are rejected.

Files are served through:

```text
GET /attachments/:id/file
GET /attachments/:id/file?variant=thumb
GET /attachments/:id/file?variant=medium
GET /attachments/:id/file?variant=large
```

These routes require an authenticated regular user via the browser pipeline in the router.

## S3 Configuration

S3 support is enabled when the app config contains all of these keys under `:case_manager, :s3_upload`:

- `:bucket`
- `:region`
- `:access_key_id`
- `:secret_access_key`

Optional keys:

- `:host`
  Use this for S3-compatible providers or MinIO.
- `:addressing_style`
  Controls bucket addressing in presigned URLs. Defaults to `:virtual_host`. Set `:path` for MinIO or other S3-compatible providers that expect `/bucket/key` URLs.
- `:scheme`
  Explicit scheme for presigned URLs. Defaults to `"https"`.
- `:key_prefix`
  Defaults to `"uploads"`.
- `:signed_url_ttl_seconds`
  Defaults to `900` (15 minutes) for both upload and download URLs.
- `:session_token`
  Needed for temporary AWS credentials.

Example config:

```elixir
config :case_manager, :s3_upload,
  bucket: "case-manager-attachments",
  region: "eu-west-1",
  access_key_id: System.fetch_env!("AWS_ACCESS_KEY_ID"),
  secret_access_key: System.fetch_env!("AWS_SECRET_ACCESS_KEY"),
  key_prefix: "uploads",
  signed_url_ttl_seconds: 900
```

Example MinIO-style config:

```elixir
config :case_manager, :s3_upload,
  bucket: "case-manager",
  region: "us-east-1",
  access_key_id: System.fetch_env!("S3_ACCESS_KEY_ID"),
  secret_access_key: System.fetch_env!("S3_SECRET_ACCESS_KEY"),
  host: "localhost:9000",
  scheme: "http",
  addressing_style: :path,
  key_prefix: "uploads"
```

In tests, prefer the same env names as the app config:

- `S3_BUCKET`
- `S3_REGION`
- `S3_URL`
- `S3_ACCESS_KEY_ID`
- `S3_SECRET_ACCESS_KEY`
- `S3_HOST`
- `S3_SCHEME`
- `S3_ADDRESSING_STYLE`
  Use `virtual_host` or `path`.
- `S3_KEY_PREFIX`

## Upload Flow

When S3 is enabled:

1. The LiveView uploader asks the server for a presigned `PUT` URL.
2. The browser uploads the file directly to the object store.
3. The event submission persists attachment metadata in Postgres.
4. Background tasks generate image variants when needed.

When S3 is disabled:

1. Phoenix stores the temporary upload locally.
2. The app copies it into `priv/static/uploads`.
3. The event submission persists attachment metadata in Postgres.
4. Background tasks generate image variants when needed.

## Image Variants

For supported image types, the app stores metadata for:

- `original`
- `thumb` up to 320px
- `medium` up to 800px
- `large` up to 1600px

Supported resizable formats:

- `.jpg`
- `.jpeg`
- `.png`
- `.webp`

If the source image is already smaller than a target size, the variant metadata is still filled in and the original file is reused logically for that size.

## Auth And CSP

Attachments are intentionally not exposed as public static files.

- Local attachments are served by `AttachmentController`.
- S3 attachments are served by redirecting to a short-lived presigned `GET` URL.
- The Content Security Policy includes the configured S3 origin when S3 is enabled so browser uploads and image rendering continue to work.

## Testing

Relevant tests:

- `test/case_manager/uploads_test.exs`
- `test/case_manager/uploads_s3_integration_test.exs`
- `test/case_manager_web/controllers/attachment_controller_test.exs`
- `test/case_manager/events_test.exs`

S3 integration test specific overrides:

- `S3_TEST_HEALTHCHECK_URL`

This is only for the integration test readiness check. Endpoint, scheme, bucket, region, and credentials come from the normal `:s3_upload` config.

Run the focused suite with:

```bash
mix test test/case_manager/uploads_test.exs \
  test/case_manager/uploads_s3_integration_test.exs \
  test/case_manager_web/controllers/attachment_controller_test.exs \
  test/case_manager/events_test.exs
```
