# Installing CaseManager

The recommended and only officially supported install method is using a container engine, such as Docker or Podman.

## Prerequisites

- Docker with Compose support (or Podman)
- A server or host where you can clone this repository. Recommended specs: 512MB RAM, 2 CPU cores, 1GB disk.
- A MapBox token, can be obtained for free on the [MapBox website](https://www.mapbox.com/).

## Steps

1. Clone the repository and enter it.

   ```sh
   git clone <repo-url>
   cd casemanager
   ```

2. Bootstrap a `.env` file with random secrets and an empty overlay runtime config:

   ```sh
   ./scripts/generate-env.sh
   ```

3. Edit the `.env` and set at least:
   - `DOMAIN`
   - `MAP_BOX_TOKEN` if you need the live map

4. If you need workers enabled, edit `config/overlay/runtime.exs`. Example:

   ```elixir
   import Config

   config :case_manager, :worker_configs, [
     {
       Datasources.LivePositionsSupervisor,
       [
         name: :LivePositionSupervisor
       ]
     }
   ]
   ```

5. Start the database first.

   ```sh
   docker compose up -d postgres-db
   ```

6. Run migrations and create the first admin account.

   Run database migrations:

   ```sh
   docker compose run --rm core sh /app/bin/migrate
   ```

   Then create the first admin. If you omit `--password`, the command generates
   a strong password and prints it once:

   ```sh
   docker compose run --rm core sh /app/bin/admin user create \
     --email admin@example.org \
     --name "Admin User"
   ```

   You can pass `--password "a long temporary password"` if you prefer to set one
   explicitly.

7. Start the full stack.

   ```sh
   docker compose up -d
   ```

8. Optional: enable or adapt the reverse proxy labels in `docker-compose.yml` for your own TLS setup.

## Configuration

### API Access

If you would like to enable the API in production, set `ENABLE_API=true` in the `.env` file. For security reasons not every user can use the API; give the user the `api` role on the user management page. The API role has full access to the API and is not restricted by other roles.

### Case prefixes

By default the following prefixes are allowed for cases: "DC", "AP", "EB", "3SC". If you would like to configure this, add something like the following to `config/overlay/runtime.exs`:

```elixir
config :case_manager, :valid_case_prefixes, ["FOO", "BAR"]
```

## Notes

- For production user administration and runtime configuration details, see
  [ADMINISTRATION.md](ADMINISTRATION.md).
- Installs from before PostgreSQL 19 (data in `./.postgres`) must migrate their
  database before using the current `docker-compose.yml`: see
  [POSTGRES_UPGRADE.md](POSTGRES_UPGRADE.md).
- If you need to regenerate the file, remove or rename the existing `.env` first.
- The default worker configuration is empty.
- For local development, use [CONTRIBUTING.md](CONTRIBUTING.md).
