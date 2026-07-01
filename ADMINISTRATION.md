# Administering CaseManager

This guide covers user administration for production containers and local
development environments.

## Running Admin Commands

The release contains an admin CLI at `/app/bin/admin`. In development or
non-Docker deployments, the same commands are available through `mix admin`.

With Docker Compose:

```sh
docker compose exec core /app/bin/admin --help
```

With Docker directly:

```sh
docker exec -it <container> /app/bin/admin --help
```

In a local development checkout:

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
  --role readonly \
  --permission api_access
```

Delete a user:

```sh
docker compose exec core /app/bin/admin user delete --email user@example.org
```

Reactivate a user:

```sh
docker compose exec core /app/bin/admin user reactivate --email user@example.org
```

Accounts become inactive when their `last_login_date` is older than the
configured threshold. Reactivation sets it to the current UTC timestamp.

## First Admin Account

For a fresh database, run migrations before creating the first admin:

```sh
docker compose run --rm core sh /app/bin/migrate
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

The core supports configuration for allowed case ID prefixes and account
inactivity. See the example runtime configuration for the available core
settings.

## Environment Parameters

These environment variables are read by release runtime configuration or the
provided Compose file:

- `SECRET_KEY_BASE`: required in production for signing and encrypting web secrets.
- `DATABASE_URL`: required in production for the PostgreSQL database.
- `POOL_SIZE`: optional database pool size. Defaults to `10`.
- `ECTO_IPV6`: set to `true` or `1` to enable IPv6 socket options.
- `PHX_HOST`: public host name used in endpoint URL generation.
- `PORT`: HTTP port inside the container. Defaults to `4000`.
- `DNS_CLUSTER_QUERY`: optional DNS query used for clustering.
- `MAP_BOX_TOKEN`: Mapbox token for map rendering.
- `ENABLE_API`: set to `true` to enable REST API routes in production.
- `PHX_SERVER`: set by `/app/bin/server` to enable the Phoenix endpoint.
