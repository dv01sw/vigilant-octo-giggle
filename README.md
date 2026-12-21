# Civil Case Manager

**Civil Case Manager** is a real-time platform designed for the humanitarian sector to manage cases, track vessel and aircraft movements, and process and log incoming events. Built with Elixir, Phoenix, and LiveView, it provides a robust solution for situational awareness and data management.

### Key Features

- **Case Management**: Tracking of cases, including a variety of metadata fields, linking involved assets to specific cases, adding log entries to cases to document cases as they develop.
- **Geospatial Intelligence**: Show cases with surrounding assets on a map in real-time. Defining operational zones, create geofenced alerts and manage places of interest.
- **Event Automation**: Configurable worker services can ingest information and match it to relevant cases, reducing documentation work.
- **Real-time Collaboration**: Changes done by any user are pushed immidiately to all other connected clients.

<img src="priv/static/screenshots/Map.png" width="48%" /> 
<img src="priv/static/screenshots/Form.png" width="48%" />

You can find a full overview of the project in the [OVERVIEW.md](guides/OVERVIEW.md) file.

## Tech Stack

- Erlang/OTP 29 or later
- Elixir 1.20 or later
- PostgreSQL 13 or later
- PostGIS

This project is built using the Phoenix Framework, which provides a powerful and flexible web development framework. It's executed on the Erlang VM, which was created to create scalable and fault-tolerant realtime systems.

## Installing

For the recommended Docker-based installation path, see [INSTALL.md](INSTALL.md).

## Developing

For development instructions, including setup, database configuration, and adding new workers, please refer to [CONTRIBUTING.md](CONTRIBUTING.md).

## Contributing

Contributions are welcome and encouraged. To contribute, please follow these steps:

- Fork the repository
- Follow the [CONTRIBUTING.md](CONTRIBUTING.md) guide to set up your development environment
- Create a new branch for your changes
- Run `mix test` and `mix format`over your changes
- Open a merge request here
