# Civil Case Manager

**Civil Case Manager** is a real-time platform designed for the humanitarian sector to manage cases, track vessel and aircraft movements, and process and log incoming events. Built with Elixir, Phoenix, and LiveView, it provides a robust solution for situational awareness and data management.

### Key Features

- **Case Management**: Tracking of cases, including a variety of metadata fields, linking involved assets to specific cases, adding log entries to cases to document cases as they develop.
- **Geospatial Intelligence**: Show cases with surrounding assets on a map in real-time. Defining operational zones, create geofenced alerts and manage places of interest.
- **Event Automation**: Configurable worker services (e.g., IMAP, Slack, Live Positions) that automatically ingest information and match it to relevant cases, to reduce workload when documenting.
- **Real-time Collaboration**: Changes done by any user are pushed immidiately to all other connected clients.

<img src="screenshots/Map.png" width="48%" /> 
<img src="screenshots/Form.png" width="48%" />

## Requirements

- Erlang/OTP 24 or later
- Elixir 1.18 or later
- PostgreSQL 13 or later
- PostGIS

This project is built using the Phoenix Framework, which provides a powerful and flexible web development framework. It's executed on the Erlang VM, which was created to create scalable and fault-tolerant realtime systems.

## Developing

For comprehensive development instructions, including setup, database configuration, and adding new workers, please refer to [DEVELOPING.md](DEVELOPING.md).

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

Follow the [DEVELOPING.md](DEVELOPING.md) guide for setup and run the server with `MIX_ENV=prod`.

## Contributing

Contributions are welcome and encouraged. To contribute, please follow these steps:

- Fork the repository
- Create a new branch for your changes
- Run `mix test` and `mix format`over your changes
- Open a merge request here
