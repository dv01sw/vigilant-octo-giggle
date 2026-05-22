### Developing CaseManager

Heyyyyy, thanks for your interest!

### Prerequisites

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

1. **First User**: To create a first user (essential for logging in) set these environment variables in your terminal before starting the server:

```bash
export FIRST_ACCOUNT_EMAIL="admin@localhost.local"
export FIRST_ACCOUNT_PASSWORD="admin"
```

Alternatively, run `mix user.create` to create a new user interactively. 2. **Setup Script**: Run `mix setup` to install dependencies and setup the database (create, migrate, seed) in one go. 3. Set MapBox token as environmental var: `export MAP_BOX_TOKEN=.....` 4. Start the local server: `mix phx.server`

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
