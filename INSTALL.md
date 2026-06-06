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

2. Bootstrap a `.env` file with random secrets:

   ```sh
   ./scripts/generate-env.sh
   ```

3. Edit the `.env` and set at least:
   - `DOMAIN`
   - `MAP_BOX_TOKEN` if you need the live map

4. If you need workers enabled, create `config/dynamic/runtime.exs` and update the
   `docker-compose.yml` volume mount so that file is mounted at
   `/app/config/dynamic/runtime.exs`. Example:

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

   Starting the full stack first is possible, but not the recommended path here. The `core`
   container runs migrations on boot, and `depends_on` only controls startup order, not
   database readiness. Starting `postgres-db` first makes the initial bootstrap flow more
   predictable.

6. Create the first admin account.

   ```sh
   docker compose run --rm core /app/bin/bootstrap_first_account
   ```

   If `FIRST_ACCOUNT_EMAIL` is unset, the command prompts for it. If `FIRST_ACCOUNT_PASSWORD` is unset, it generates a strong password and prints it once.

7. Start the full stack.

   ```sh
   docker compose up -d
   ```

8. Optional: enable or adapt the reverse proxy labels in `docker-compose.yml` for your own TLS setup.

## Configuration

### API Access

If you would like to enable the API set `ENABLE_API=true` in the `.env` file. For security reasons not any user can use the API, you must assign them the `api` permission on the User managment page.

### Case prefixes

By default the following prefixes are allowed for cases: "DC", "AP", "EB", "3SC". If you would like to configure this, add something like the following to `config/dynamic/runtime.exs`:

```elixir
config :case_manager, :valid_case_prefixes, ["FOO", "BAR"]
```

## Notes

- If you need to regenerate the file, remove or rename the existing `.env` first.
- The default worker configuration is empty.
- For local development, use [DEVELOPING.md](DEVELOPING.md).
