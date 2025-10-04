# Civil Case Manager & Logger

A realtime case managment and event processing platform for the humantarian sector.
Comes with a number of configurable worker services that can process incoming information and match it automatically to cases.
Current workers: IMAP, Slack (archived in this repo) and Live Positions. Workers can be written with small amounts of code: The IMAP workers weighs around 100LOC, the Slack worker 200LOC.

## Requirements

- Erlang/OTP 24 or later
- Elixir 1.14 or later
- PostgreSQL 13 or later
- PostGIS

This project is built using the Phoenix Framework, which provides a powerful and flexible web development framework. It's executed on the Erlang VM, which was created to create scalable and fault-tolerant realtime systems.

## Developing

### Setup

- Install Phoenix and Elixir. The Phoenix docs have a [good overview on this](https://hexdocs.pm/phoenix/installation.html).
- Install Postgres and PostGIS.
- Setup a postgres user with the permission to create tables. By default we expect a user `casemanager`, password `casemanager` and database `casemanager`. You can customize them in the `config/dev.exs`.
- To create a first user (you probably want this unless you like to look at login screens) set these environment variables in your terminal:

```bash
export FIRST_ACCOUNT_EMAIL="admin@localhost.local"
export FIRST_ACCOUNT_PASSWORD="admin"
```

- Alternatively you can also run `mix user.create` to create a new user interactively.
- Run `mix setup` to install and setup dependencies
- Start the server with `mix phx.server`
  Now you can visit [`localhost:4000`](http://localhost:4000) from your browser.
  To get started install the requisites listed above. For development you need a Postgres server with PostGIS installed.

Then to launch the app run `mix phx.server` in your terminal.
If you need to reset the database while developing run `mix ecto.drop`.
Migrations can be run through the web interface (when on DEV) or with `mix ecto.migrate`.
In the Docker image they are being run on start, but this can be changed in the Dockerfile.

## Configuration

Have a look at `.env.example` for the supported config parameters. If you would like to enable the API set `ENABLE_API=true`. For security reasons not any user can use the API, you must assign them the `api` permission on the User managment page. For the maps to work you will need to set the `MAP_BOX_TOKEN`.

## Deploying

### Podman/Docker

The easiest way to run the Civil Case Manager is to use Podman or Docker. This will ensure that all the necessary dependencies are installed and configured correctly.

#### Running Docker image from CI

To easiest way to get up and running is to use the prebuild images from Gitlab:

1. Clone this repo into a server
2. Copy the environment file and modify it as needed:

   `cp .env.example .env`


3. Create a runtime.exs in the root level of the repo:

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

4. Optionally enable the traefik reverse proxy in the compose file. Alternative: Handle SSL termination with Nginx, Caddy etc.

5. Start all services using Docker Compose:

   `docker compose up`


#### Building Docker image manually
To build the Docker container, make sure you have Docker installed on your system:

1. `cd` into the project root directory containing the Dockerfile.
2. Copy the environment file and modify it as needed:

   `cp .env.example .env`

3. Build the Docker image:

   `docker build -t civilcasemanager .`

4. Once the build is complete, you can run the container using Docker Compose:

   `docker compose up`

   This command will start both the Civil Case Manager and a PostgreSQL database.

5. The default configuration will have no workers defined. To setup workers to listen to incoming events, create a `workers.exs` configuration file, and modify the docker-compose file to link it into the container:

```
 volumes:
   - /path/to/runtime.exs:/app/config/runtime.exs
```

Refer to config/runtime.exs.EXAMPLE for an example of a runtime.exs file.

The Civil Case Manager & Logger should now be running in a Docker container along with a PostgreSQL database, and accessible on port 4000.

### Without Docker

Follow the Developing for setup and run the server with `MIX_ENV=prod`

## Developing Advanced

### Adding new workers

To add new workers to the Civil Case Manager, you can follow these steps:

1. Create a new module for your worker in the `lib/datasources` directory.
2. Add both a supervisor and an a worker process.
3. The supervisor will be responsible to spawning on or more worker processes.
4. The worker processes do the actual job of conencting to some external service and receiving data
5. Once you have received data, pass it onto the core application using `CaseManager.FetchEvent` structs:

```elixir
    event = %CaseManager.FetchEvent{
      type: IMAPSupervisor.event_type(),
      body: extract_body(message.body),
      from: extract_email_address(message.from),
      title: message.subject,
      received_at: DateTime.utc_now()
    }

    manager_pid = Process.whereis(:fetch_manager)
    GenServer.cast(manager_pid, {:new_event, event})
```

Refer to IMAP and Slackworkers for an existing implementation.

### Configuration

#### Case prefixes
By default the following prefixes are allowed for cases: "DC", "AP", "EB", "3SC". If you would like to configure this, add something like the following to the mounted dynamic/runtime.exs
```elixir
config :case_manager, :valid_case_prefixes, ["FOO", "BAR"]
```

## Contributing

Contributions are welcome and encouraged. To contribute, please follow these steps:

- Fork the repository
- Create a new branch for your changes
- Run `mix test` and `mix format`over your changes
- Open a merge request here
