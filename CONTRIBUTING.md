### Developing CaseManager

Heyyyyy, thanks for your interest!

### Dev Environment

Here is what you need to start developing CaseManager:

- [Elixir 1.20 or later](https://elixir-lang.org/install.html) installed. In Ubuntu the included DEB is too old. Use the install script or the `asdf` package manager
- Postgres (13 or later) and PostGIS installed and running
- A Postgres user with the name `casemanager` and password `casemanager`
- A DB `casemanager` and a DB `sarchive` with user `casemanager` as the owner.
- Git (or JJ, highly recommended) installed
- a Mapbox API key if you want to use the live map (free)

```shell
export KERL_CONFIGURE_OPTIONS="--without-javac"
# install erlang
asdf plugin add erlang https://github.com/asdf-vm/asdf-erlang.git
asdf install erlang 29.2.1

# install elixir
asdf plugin add elixir https://github.com/asdf-vm/asdf-elixir.git
asdf install elixir 1.20.5-otp-29

asdf global elixir 1.20.5-otp-29
export PATH="${ASDF_DATA_DIR:-$HOME/.asdf}/shims:$PATH"

```

### Starting

1. **Setup Script**: Run `mix setup` to install dependencies and set up the database.

2. **First User**: Create the first admin. If you omit `--password`, the command
   generates a strong password and prints it once:

```bash
mix admin user create --email admin@localhost.local --name "Local Admin"
```

For additional users, use `mix admin user create`.

Activate node modules:

```bash
cd assets
npm i
```

3. **Map Token**: Set a MapBox token if you want the live map.

   ```bash
   export MAP_BOX_TOKEN=.....
   ```

4. **Start the Server**: Run:

   ```bash
   mix phx.server
   ```

### Installing private plugins

Core builds and runs without private plugins. From a core checkout, install one
plugin or all plugins from the private Git repository before compiling:

```sh
mix plugin.install GIT_REPO PLUGIN_NAME
mix plugin.install GIT_REPO PLUGIN_NAME --reinstall
mix plugin.install GIT_REPO -a --yes
mix plugin.install GIT_REPO -a --exclude PLUGIN_NAME --no-migrate
```

The core router is used unless an installed plugin supplies `router_override/0`.
Only one plugin may supply this callback.

The installer also accepts a local Git checkout and installs all plugins when no
name is given. It copies declared code, tests, assets, and migrations into the
current app tree, rejects conflicting paths, and generates the browser hook imports.
Installed paths and the generated private hook file are ignored by Git.
The generated `assets/css/app.plugins.css` Tailwind wrapper is ignored as well;
it lets Tailwind scan installed plugins without publishing their names in core.
Plugin migration filenames use `<14-digit-version>_plugin_<description>.exs`
so installed migrations in the flat Ecto directories are ignored without
listing individual files. Existing migration versions are preserved.
Pass `--reinstall` to refresh an already installed plugin from its source. The
installer overwrites that plugin's existing files, preserves installed migration
files, and adds any new migrations; without the flag, destination conflicts
remain an error.
When plugins add migrations, the task asks whether to run pending migrations.
Use `--yes` to run them without a prompt or `--no-migrate` when assembling a
release without a database.
Plugins can declare Mix dependencies, which are fetched automatically during
installation and locked in the ignored `lib/plugins/.mix.plugins.lock` file.
Use `--no-deps --no-migrate` to defer fetching and migrations to a build pipeline.
If dependency fetching fails after files are installed, retry with `mix deps.get`.
Run it in a disposable checkout when building a release.

## Helpful Commands

- **Database Reset**: If you need to reset the database while developing run `mix ecto.drop`.
- **Migrations**: Migrations can be run through the web interface (when on DEV) or with `mix ecto.migrate`.

## Advanced Development

### Integration tests

Some integration tests are excluded by default in `test/test_helper.exs`. Run them explicitly with `mix test --include <tag> --only <tag>`.

The live map browser tests require Chromium and ChromeDriver. Build their test assets before running them:

```sh
mix assets.build.wallaby
mix test --include feature --include livemap_feature --include requires_wallaby --only livemap_feature
mix assets.build
```

The Wallaby build substitutes Mapbox to avoid network requests. The final command restores the normal development assets.

#### S3 / MinIO

The S3 integration test is written against a real S3-compatible service. MinIO is the intended local target.

Start MinIO:

```bash
docker run --rm \
  -p 9000:9000 \
  -p 9001:9001 \
  -e MINIO_ROOT_USER=minioadmin \
  -e MINIO_ROOT_PASSWORD=minioadmin \
  -e MINIO_DOMAIN=minio \
  pgsty/minio:RELEASE.2026-08-04T00-00-00Z \
  server /data --console-address :9001
```

Then run the test:

```bash
export S3_URL="http://localhost:9000/"
export S3_SCHEME="http"
export S3_ACCESS_KEY_ID="minioadmin"
export S3_SECRET_ACCESS_KEY="minioadmin"
export S3_BUCKET="case-manager"
export S3_REGION="us-east-1"
export S3_KEY_PREFIX="uploads"

export S3_TEST_HEALTHCHECK_URL="http://localhost:9000/minio/health/ready"

mix test --include s3_integration --only s3_integration
```

`S3_*` configures the app's actual upload signer and storage settings. `S3_SCHEME` is explicit and no longer inferred from `S3_URL`. `S3_TEST_HEALTHCHECK_URL` is only for the integration test harness so it can wait for the local S3-compatible service to be ready before running.

The test creates the bucket if needed and uploads real objects through the same presigning code used by the app.

### Adding new workers

To add new workers to the Civil Case Manager, you can follow these steps:

1. Create a new module for your worker in the `lib/datasources` directory.
2. Add both a supervisor and a worker process.
3. The supervisor will be responsible for spawning one or more worker processes.
4. The worker processes do the actual job of connecting to some external service and receiving data.
5. Once you have received data, pass it onto the core application using `CaseManager.FetchEvent` structs:

```elixir
    event = %CaseManager.FetchEvent{
      type: MyWorker.event_type(),
      body: extract_body(message.body),
      from: extract_email_address(message.from),
      title: message.subject,
      received_at: DateTime.utc_now()
    }

    manager_pid = Process.whereis(:fetch_manager)
    GenServer.cast(manager_pid, {:new_event, event})
```

Use an existing core worker as a reference for supervision and event delivery.

#### Building Docker image manually

To build the Docker container, make sure you have Docker installed on your system:

1. `cd` into the project root directory containing the Dockerfile.
2. Copy the environment file and modify it as needed:

   `./scripts/generate-env.sh`

3. Build the Docker image:

   `docker build -t civilcasemanager .`

4. Once the build is complete, you can run the container using Docker Compose:

   `docker compose up`

   This command will start both the Civil Case Manager and a PostgreSQL database.

5. The default configuration starts no optional services or datasource workers.
   Edit `config/overlay/runtime.exs` to set `:service_configs` for application
   services and `:worker_configs` for datasource workers. Add
   `CaseManager.AttachmentVariantGenerator` to `:service_configs` if image attachments
   should generate variants. Existing deployments need this entry to continue
   generating variants. Mount the file into the container at the path below:

```
 volumes:
   - /path/to/config/overlay/runtime.exs:/app/runtime.exs:ro
```

Refer to `config/overlay/runtime.exs.EXAMPLE` for examples of both lists. See `ADMINISTRATION.md` for details.

CaseManager should now be running in a Docker container along with a PostgreSQL database, and accessible on port 4000.
