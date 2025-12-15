### Developing CaseManager

Heyyyyy, thanks for your interest!

### Prerequisites

Here is what you need to start developing CaseManager:

- [Elixir 1.18 or later](https://elixir-lang.org/install.html) installed. In Ubuntu the included DEB is too old. Use the install script or the `asdf` package manager
- Postgres and Postgis installed and running
- A Postgres user with the name `casemanager` and password `casemanager`
- A DB `casemanager` and a DB `sarchive` with user `casemanager` as the owner.
- Git (or JJ, highly recommended) installed

### Starting

- Install the project dependencies: `mix deps.get`
- Set some environmental vars: `export MAP_BOX_TOKEN=.....`
- Start the local server: `mix phx.server`
