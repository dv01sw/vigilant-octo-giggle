# Bundled plugins

Each immediate subfolder with a `plugin.ex` file is discovered at compile time.
For example, `lib/plugins/example/plugin.ex` defines
`CaseManager.Plugins.Example`. Adding or removing a folder requires
recompilation and deployment; plugins are not toggled at runtime.

The descriptor exports:

- `id/0`: a unique atom.
- `live_routes/0`: maps with `:path`, `:view`, `:action`, and `:auth`.
- Optionally, `controller_routes/0`: maps with `:method`, `:path`,
  `:controller`, `:action`, and `:auth`. The `:regular_reduced` group uses the
  reduced browser and regular-user authentication pipelines.
- `nav_items/2`: navigation entries for a user and layout variant. Set
  `placement: :advanced` on a link to place it in the Advanced menu.
- `permission_grants/1`: `{:all, schema}` or `{:read, schema}` entries.
- Optionally, `background_map_layers/0`: maps with unique `id`, `source`, `icon`, `title`, `default_visible`, GeoJSON `data`, and `layers_light` and `layers_dark` lists of Mapbox layer definitions. Use the same layer IDs in both themes. The host adds the source and styles on each map style load and persists the toggle by `id`.
- Optionally, `map_tools/0`: map tool descriptors with an ID, route action and
  path, button details, form component, GeoJSON source, and tool module. The
  module supplies `available?/0`, `run/1`, and `layers/1` for each theme.
- Optionally, `event_types/0`: event definition modules exposing `type/0` and
  `definition/0`. These join the core event type registry; duplicate types fail.
- Optionally, `datasources/0`: maps with a datasource `:module` and its
  `:placement` (`:service` or `:worker`). Declarations are checked against
  runtime `service_configs` and `worker_configs`. They do not start processes;
  each deployment still selects its datasource child specs explicitly.
- Optionally, `router_override/0`: a router module selected at compile time
  when this plugin is installed. With no override, core uses
  `CaseManagerWeb.Router`; multiple overrides fail the build. An override
  provider may also implement `error_renderer/0` to supply a module with
  `render/2` for branded error pages.
- Optionally, `live_positions_policy/0`: a module that can process track events
  through `handle_event/2` and decorate track metadata through `decorate_track/2`.
  Only one installed plugin may provide a policy.
- Optionally, `reporting_cutoff/0`: a date or `nil` exposed to other plugins.
  Only one installed plugin may provide a cutoff.

Routes are installed inside the existing Phoenix router at compile time so
Phoenix can build verified routes. The `:auth` value chooses a router group:
`:docs`, `:admin`, `:regular`, or `:authenticated`. Every group has both a
matching plug and a LiveView `on_mount` check. Add new authorization groups to
the router and registry together.

Put plugin contexts, schemas, LiveViews, and templates under the plugin folder.
Put their tests under `test/plugins/<plugin_name>/`.
Private plugins are installed with `mix plugin.install GIT_REPO NAME` or
`mix plugin.install GIT_REPO -a`. Use `-a --exclude NAME` to omit a plugin
from an assembled edition. Pass `--reinstall` to refresh existing plugin files
and install newly added migrations. The installer reads `plugins.json`, copies
matching plugin folders and declared extra files, and generates the browser
hook imports used by the existing `app.js` bundle. It also copies plugin
migrations into the app's normal Ecto migration directory.
An optional `lib/plugins/<plugin_name>/mix_deps.exs` returns a list of normal
Mix dependency tuples. Pin Git dependencies to a commit. The installer rejects
conflicting dependency declarations and fetches new dependencies automatically;
their combined lock is stored in the ignored `lib/plugins/.mix.plugins.lock`.
Use `--no-deps --no-migrate` to defer fetching and migrations to a build pipeline.
Plugin-owned static assets can be declared in `plugins.json` as extra files
under `priv/static/plugins/<plugin_name>/`; the installer leaves this directory
ignored in a core checkout.
The installer also generates the ignored `assets/css/app.plugins.css` wrapper.
It registers every locally installed plugin as a literal Tailwind source while
keeping plugin names out of the public `assets/css/app.css` file.
Keep migrations in the plugin repository under
`priv/plugins/<plugin_name>/migrations/`, or
`priv/plugins/<plugin_name>/live_positions_repo/migrations/` for the second
repo. Name each file `<14-digit-version>_plugin_<description>.exs`. The
installer copies these into the flat Ecto migration directories; the `plugin`
marker lets `.gitignore` ignore installed migrations with directory patterns.
When renaming an existing migration, preserve its 14-digit version so databases
that already ran it do not run it again.

Map tools are rendered by the live map. Their forms send
`{:start_map_tool, id, params}` to the parent LiveView. A tool's `run/1` returns
`{:ok, geojson}` or `{:error, message}`; the map host handles the async request
and sends the result to the declared source. The browser reads layer and URL
declarations from the rendered map, without per-plugin JavaScript imports.
