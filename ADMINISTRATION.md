# Administering CaseManager

This guide covers administration tasks for production containers and local
development environments.

## Running Admin Commands

The release contains an admin CLI at `/app/bin/admin`. In development or
non-Docker deployments, the same commands are available through `mix admin`.

Currently there are only commands available for user administration.

With Docker Compose:

```sh
docker compose exec core /app/bin/admin --help
```

With Docker directly:

```sh
docker exec -it <container> /app/bin/admin --help
```

In a local development checkout or non-Docker installs:

```sh
mix admin --help
```

In Docker, the command starts a short-lived release process, loads runtime
configuration, connects to the configured database, performs the operation,
prints a result, and exits. In development, `mix admin` runs the same command
logic after starting the app in the current Mix environment.

## User Administration

Create a user:

```sh
docker compose exec core /app/bin/admin user create \
  --email user@example.org \
  --name "User Name" \
  --role admin
```

If `--password` is omitted, the command generates a strong password and prints
it once. If `--role` is omitted, new users default to `admin`.

In development, use the same arguments after `mix admin`:

```sh
mix admin user create \
  --email user@example.org \
  --name "User Name" \
  --role admin
```

Create a user with API access:

```sh
docker compose exec core /app/bin/admin user create \
  --email api@example.org \
  --name "API User" \
  --password "a long temporary password" \
  --role api
```

Delete a user:

```sh
docker compose exec core /app/bin/admin user delete --email user@example.org
```

Deletion requires confirmation with `y` (the default is no). The standalone
release CLI deletes the user's tokens but does not close existing LiveView
connections. Delete the user in the web admin interface to disconnect those immediately.

Reactivate a user:

```sh
docker compose exec core /app/bin/admin user reactivate --email user@example.org
```

Accounts are automatically treated as inactive when their `last_login_date` is
older than the configured inactivity threshold. Reactivation resets
`last_login_date` to the current UTC timestamp.

## First Admin Account

For the first admin account on a fresh database, run migrations first:

```sh
docker compose run --rm core sh /app/bin/migrate
```

Then create an admin user:

```sh
docker compose run --rm core sh /app/bin/admin user create \
  --email admin@example.org \
  --name "Admin User"
```

In development or non-Docker installs:

```sh
mix ecto.migrate
mix admin user create --email admin@example.org --name "Admin User"
```

If `--password` is omitted, `user create` generates a strong password and prints
it once. Pass `--password "a long temporary password"` to set one explicitly.

## Runtime Configuration

Production releases read dynamic Elixir configuration from `/app/runtime.exs`.
The provided Compose setup mounts it from `config/overlay/runtime.exs`. Keep
credentials in deployment secrets and keep deployment-specific runtime files
out of source control.

Example:

```elixir
import Config

config :case_manager, :security,
  deactivate_accounts_inactivity: 90

config :case_manager, :valid_case_prefixes, ["MYNGO","DC", "AP", "3SC", "EB"]

config :case_manager, :worker_configs, [
  {Datasources.LivePositionsSupervisor, [name: :LivePositionSupervisor]}
]

config :case_manager, :service_configs, [
  CaseManager.AttachmentVariantGenerator
]
```

Available dynamic config keys:

- `config :case_manager, :worker_configs, [...]` starts configured datasource
  supervisors. See `config/overlay/runtime.exs.EXAMPLE`.
- `config :case_manager, :service_configs, [...]` starts optional application
  services. Add `CaseManager.AttachmentVariantGenerator` to generate image attachment
  variants after uploads. Without it, original attachments remain available but
  image variants are not generated. The default is `[]`; existing deployments
  must add the service explicitly to continue generating variants.
- `config :case_manager, :valid_case_prefixes, [...]` controls allowed case ID
  prefixes.
- `config :case_manager, :security, deactivate_accounts_inactivity: days`
  controls automatic account inactivity. The default is `90`.

## User Roles and Permissions

Access to cases, events, and related resources is controlled by the user's
role (see `CaseManager.Auth.Permissions`). The following roles exist:

- `admin`: full access to all resources, including user management and all
  attachments.
- `ops_admin`: full access to cases, places, actors, zones, mail templates,
  events, positions, and tags, but no user management.
- `documentation`: full access to cases, places, actors, events, positions,
  and passengers; read access to zones and mail templates; no user
  management. Can set every case status.
- `ops`: read, create, and update cases; read and create positions; read
  access to places, actors, and events; create events. No access to zones,
  mail templates, tags, or passengers.
- `commenter`: read access to cases, positions, places, actors, zones, mail
  templates, tags, and events; can create events.
- `readonly`: read access to cases, places, actors, events, positions,
  passengers, and tags. No write access.
- `user`: legacy role scheduled for removal. Broad access similar to
  `documentation`.
- `api`: used for REST API token access. Holds no regular UI permissions.
- `map_only`: holds no resource permissions. Users with this
  role cannot open any case, event, or resource page. However, the live map
  is available to them, so they can see all cases on the map that have status `open` and either occurred or
  recorded a position within the last 24 hours (see
  `CaseManager.Cases.list_current_cases/0`), including each shown case's
  complete stored position history. Cases disappear from the map once they
  are closed or no longer have recent activity. All other case pages remain
  subject to the normal role-based permission checks.

Only `admin` and `documentation` roles are considered documentation users
and can reach the documentation-only routes. All roles except `map_only` are
regular users for the application routes.

Case status changes are restricted by role: only `admin` and `documentation`
users can set every case status. All other roles can only set `open` and
`ready_for_documentation` (plus a case's existing status).

## TLS and HTTPS

**Web endpoint.** You need to terminate TLS at a reverse proxy (Traefik in the
provided Compose setup; to serve HTTPS from the app itself, see
[Using SSL](https://hexdocs.pm/phoenix/using_ssl.html) in the Phoenix docs),
which forwards requests to the app over HTTP with an `X-Forwarded-Proto` header.
In production the app trusts that header, redirects plain HTTP requests to HTTPS
and sends an HSTS header.

Traefik and Caddy set `X-Forwarded-Proto` by default and replace any value sent
by clients. nginx does neither: set it with
[`proxy_set_header`](https://nginx.org/en/docs/http/ngx_http_proxy_module.html#proxy_set_header),
or every request is seen as HTTP and redirected in a loop.

**Databases.** Both database connections (`CaseManager.Repo` for the main
database and `CaseManager.LivePositionsRepo` for live positions) use TLS.

- **Bundled `postgres-db` host:** encrypted, but the certificate is not
  verified. This relies on the Compose network being reachable only by trusted
  containers on the same host.
- **Any other host** (for example an external `POS_DATABASE_URL`): the
  certificate chain is verified against the system trust store and must match
  the host name in the URL.

To use a private CA or change these settings, override the `ssl` option for the
repository in the deployment's runtime config (`/app/runtime.exs`, mounted from
`config/overlay/runtime.exs` in the provided Compose setup), for example:

```elixir
config :case_manager, CaseManager.LivePositionsRepo,
  ssl: [cacertfile: "/path/to/ca.crt"]
```

## Environment Parameters

These environment variables are read by release runtime config or the provided
Compose file:

- `SECRET_KEY_BASE`: required in production for signing/encrypting web secrets.
- `DATABASE_URL`: required in production for the main PostgreSQL database.
- `POS_DATABASE_URL`: optional PostgreSQL/PostGIS database for live positions.
- `POOL_SIZE`: optional main database pool size. Defaults to `10`.
- `ECTO_IPV6`: set to `true` or `1` to enable IPv6 socket options.
- `PHX_HOST`: public host name used in endpoint URL generation.
- `PORT`: HTTP port inside the container. Defaults to `4000`.
- `DNS_CLUSTER_QUERY`: optional DNS query used for clustering.
- `MAP_BOX_TOKEN`: Mapbox token for map rendering.
- `ENABLE_API`: set to `true` to enable REST API routes in production.
- `PHX_SERVER`: set by `/app/bin/server` to enable the Phoenix endpoint.
