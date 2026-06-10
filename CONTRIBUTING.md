### Developing CaseManager

Heyyyyy, thanks for your interest!

### Dev Environment

Here is what you need to start developing CaseManager:

- [Elixir 1.18 or later](https://elixir-lang.org/install.html) installed. In Ubuntu the included DEB is too old. Use the install script or the `asdf` package manager
- Postgres (13 or later) and PostGIS installed and running
- A Postgres user with the name `casemanager` and password `casemanager`
- A DB `casemanager` and a DB `sarchive` with user `casemanager` as the owner.
- Git (or JJ, highly recommended) installed
- a Mapbox API key if you want to use the live map (free)

```shell
export KERL_CONFIGURE_OPTIONS="--without-javac"
# install erlang
asdf plugin add erlang https://github.com/asdf-vm/asdf-erlang.git
asdf install erlang 27.1

# install elixir
asdf plugin add elixir https://github.com/asdf-vm/asdf-elixir.git
asdf install elixir 1.18.4-otp-27

asdf global elixir 1.18.4-otp-27
export PATH="${ASDF_DATA_DIR:-$HOME/.asdf}/shims:$PATH"

```

### Starting

1. **First User**: For local development only, you can create a first user by setting these environment variables in your terminal before starting the server:

```bash
export FIRST_ACCOUNT_EMAIL="admin@localhost.local"
export FIRST_ACCOUNT_PASSWORD="$(openssl rand -base64 24)"
```

Alternatively, run `mix user.create` to create a new user interactively.

Activate node modules:

```bash
cd assets
npm i
```

2. **Setup Script**: Run `mix setup` to install dependencies and set up the database.

3. **Map Token**: Set a MapBox token if you want the live map.

   ```bash
   export MAP_BOX_TOKEN=.....
   ```

4. **Start the Server**: Run:

   ```bash
   mix phx.server
   ```

## Helpful Commands

- **Database Reset**: If you need to reset the database while developing run `mix ecto.drop`.
- **Migrations**: Migrations can be run through the web interface (when on DEV) or with `mix ecto.migrate`.

## Advanced Development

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

5. The default configuration will have no workers defined. To set up workers to listen to incoming events, edit `config/overlay/runtime.exs` and update the compose mount so that file is mounted into the container at the path below:

```
 volumes:
   - /path/to/config/overlay/runtime.exs:/app/runtime.exs:ro
```

See `INSTALL.md` for an example worker configuration.

CaseManager should now be running in a Docker container along with a PostgreSQL database, and accessible on port 4000.
