defmodule Mix.Tasks.Plugin.Install do
  use Mix.Task

  @shortdoc "Install one or all plugins from a Git repository"
  @moduledoc """
  Installs declared plugin code, tests, assets, and migrations into this app.

      mix plugin.install GIT_REPO PLUGIN_NAME
      mix plugin.install GIT_REPO -a
      mix plugin.install GIT_REPO -a --exclude PLUGIN_NAME
      mix plugin.install GIT_REPO -a --yes
      mix plugin.install GIT_REPO PLUGIN_NAME --reinstall

  With no plugin name, all plugins are installed. A local Git checkout is accepted
  as GIT_REPO, so distribution builds can use their pinned plugin submodule.
  The task offers to run pending migrations after installation. `--yes` runs
  them without prompting; `--no-migrate` skips them for build pipelines.
  Plugin Mix dependencies are fetched automatically. `--no-deps --no-migrate`
  defers dependency fetching and migrations to the caller.
  Existing destination files are never overwritten unless `--reinstall` is
  passed. Reinstalling refreshes files owned by the selected plugins, preserves
  existing migration files, and installs new migrations. The ignored
  `assets/js/plugin_hooks.private.js` is generated from selected plugin hooks.
  `--exclude NAME` may be repeated with `-a` to omit plugins from an edition.
  """

  @impl true
  def run(args) do
    {opts, positional, invalid} =
      OptionParser.parse(args,
        strict: [
          all: :boolean,
          yes: :boolean,
          no_migrate: :boolean,
          no_deps: :boolean,
          reinstall: :boolean,
          exclude: [:string, :keep]
        ],
        aliases: [a: :all, y: :yes]
      )

    if invalid != [] or positional == [] or length(positional) > 2 or
         (opts[:all] && length(positional) == 2) do
      Mix.raise(
        "usage: mix plugin.install GIT_REPO [PLUGIN_NAME | -a] [--exclude NAME] [--reinstall] [--yes | --no-migrate]"
      )
    end

    if opts[:yes] && opts[:no_migrate], do: Mix.raise("--yes and --no-migrate conflict")
    if opts[:no_deps] && !opts[:no_migrate], do: Mix.raise("--no-deps requires --no-migrate")
    excluded = Keyword.get_values(opts, :exclude)
    if excluded != [] and opts[:all] != true, do: Mix.raise("--exclude requires -a")

    [repo | selection] = positional

    {source, checkout_parent} =
      if File.dir?(repo) do
        {Path.expand(repo), nil}
      else
        parent = create_checkout_parent!()
        temp = Path.join(parent, "checkout")

        {output, status} =
          System.cmd("git", ["clone", "--quiet", repo, temp], stderr_to_stdout: true)

        if status != 0, do: Mix.raise("cannot clone plugin repository: #{output}")
        {temp, parent}
      end

    try do
      {migration_count, new_dependencies?} =
        install(source, List.first(selection), excluded, opts[:reinstall] == true)

      if new_dependencies? and opts[:no_deps] != true do
        run_mix!(["deps.get"])
      end

      if migration_count > 0 and
           (opts[:yes] == true or
              (opts[:no_migrate] != true and
                 Mix.shell().yes?(
                   "Run pending migrations, including #{migration_count} installed plugin migration(s), now?"
                 ))) do
        run_mix!(["ecto.migrate"])
      end
    after
      if checkout_parent, do: File.rm_rf!(checkout_parent)
    end
  end

  defp create_checkout_parent! do
    template = Path.expand("ccm-plugins-XXXXXXXXXXXX", System.tmp_dir!())

    # mktemp creates the directory with owner-only permissions in one operation.
    case System.cmd("mktemp", ["-d", template], stderr_to_stdout: true) do
      {path, 0} -> String.replace_suffix(path, "\n", "")
      {output, _status} -> Mix.raise("cannot create plugin checkout directory: #{output}")
    end
  end

  defp install(source, selected, excluded, reinstall?) do
    manifest_path = Path.join(source, "plugins.json")
    unless File.regular?(manifest_path), do: Mix.raise("missing plugins.json in #{source}")
    manifest = manifest_path |> File.read!() |> :json.decode()
    unless manifest["version"] == 1, do: Mix.raise("unsupported plugin manifest version")

    plugins = manifest["plugins"]
    ids = Enum.map(plugins, & &1["id"])

    if length(ids) != length(Enum.uniq(ids)) or
         Enum.any?(ids, &(not valid_id?(&1))) do
      Mix.raise("invalid or duplicate plugin ID")
    end

    unless is_nil(selected) or selected in ids,
      do: Mix.raise("unknown plugin: #{selected}")

    for id <- excluded, id not in ids, do: Mix.raise("unknown excluded plugin: #{id}")

    chosen =
      Enum.filter(
        plugins,
        &((is_nil(selected) or &1["id"] == selected) and &1["id"] not in excluded)
      )

    chosen_ids = MapSet.new(Enum.map(chosen, & &1["id"]))

    for plugin <- chosen, required <- plugin["requires"] || [] do
      unless required in ids and
               (MapSet.member?(chosen_ids, required) or
                  File.regular?("lib/plugins/#{required}/plugin.ex")) do
        Mix.raise("plugin #{plugin["id"]} requires #{required}")
      end
    end

    {files, hooks} =
      Enum.reduce(chosen, {[], %{}}, fn plugin, {files, hooks} ->
        id = plugin["id"]
        require_source!(source, "lib/plugins/#{id}/plugin.ex")

        files =
          Enum.reduce(["lib", "test", "assets/js", "assets/tests"], files, fn prefix, acc ->
            tree_files(source, "#{prefix}/plugins/#{id}") ++ acc
          end)

        files =
          Enum.reduce(
            [
              {"migrations", "priv/repo/migrations"},
              {"live_positions_repo/migrations", "priv/live_positions_repo/migrations"}
            ],
            files,
            fn {folder, destination}, acc ->
              Enum.reduce(tree_files(source, "priv/plugins/#{id}/#{folder}"), acc, fn
                {from, _}, inner ->
                  filename = Path.basename(from)

                  unless Regex.match?(~r/^\d{14}_[a-z0-9_]+\.exs$/, filename),
                    do: Mix.raise("invalid migration filename: #{filename}")

                  [{from, "#{destination}/#{filename}"} | inner]
              end)
            end
          )

        hooks =
          Enum.reduce(plugin["js_hooks"] || %{}, hooks, fn {name, path}, acc ->
            unless Regex.match?(~r/^[A-Z][A-Za-z0-9]*$/, name) and
                     String.starts_with?(path, "assets/js/plugins/#{id}/") do
              Mix.raise("invalid JS hook declaration: #{name}")
            end

            require_source!(source, path)
            if Map.has_key?(acc, name), do: Mix.raise("duplicate JS hook: #{name}")
            Map.put(acc, name, path)
          end)

        {files, hooks}
      end)

    extras =
      Enum.flat_map(manifest["extra_files"] || [], fn entry ->
        required = MapSet.new(entry["plugins"] || [])

        if MapSet.subset?(required, chosen_ids),
          do: [{entry["source"], entry["destination"]}],
          else: []
      end)

    files = files ++ extras
    destinations = Enum.map(files, &elem(&1, 1))

    if length(destinations) != length(Enum.uniq(destinations)),
      do: Mix.raise("conflicting destination paths in plugin manifest")

    existing_destinations = MapSet.new(for {_from, to} <- files, File.exists?(to), do: to)

    for {from, to} <- files do
      validate_path!(from)
      validate_path!(to)
      require_source!(source, from)

      if File.exists?(to) and not reinstall?,
        do: Mix.raise("conflicting destination path: #{to}")
    end

    dependency_files =
      for {from, _to} <- files,
          Regex.match?(~r|^lib/plugins/[^/]+/mix_deps\.exs$|, from),
          do: Path.join(source, from)

    installed_dependency_files = CaseManager.PluginDependencies.files()

    dependency_destinations =
      files
      |> Enum.filter(fn {from, _to} ->
        Regex.match?(~r|^lib/plugins/[^/]+/mix_deps\.exs$|, from)
      end)
      |> Enum.map(&elem(&1, 1))
      |> MapSet.new()

    retained_dependency_files =
      Enum.reject(installed_dependency_files, &MapSet.member?(dependency_destinations, &1))

    CaseManager.PluginDependencies.merge([], retained_dependency_files ++ dependency_files)

    project_dependencies =
      if reinstall? do
        replaced_dependency_names =
          []
          |> CaseManager.PluginDependencies.merge(
            Enum.filter(installed_dependency_files, &MapSet.member?(dependency_destinations, &1))
          )
          |> Enum.map(&elem(&1, 0))
          |> MapSet.new()

        Enum.reject(Mix.Project.config()[:deps], fn dependency ->
          MapSet.member?(replaced_dependency_names, elem(dependency, 0))
        end)
      else
        Mix.Project.config()[:deps]
      end

    CaseManager.PluginDependencies.merge(project_dependencies, dependency_files)

    if dependency_files != [] do
      lockfile = CaseManager.PluginDependencies.lockfile()
      File.mkdir_p!(Path.dirname(lockfile))
      unless File.exists?(lockfile), do: File.cp!("mix.lock", lockfile)
    end

    for {from, to} <- files do
      unless reinstall? and MapSet.member?(existing_destinations, to) and migration_path?(to) do
        File.mkdir_p!(Path.dirname(to))
        File.cp!(Path.join(source, from), to)
      end
    end

    imports =
      hooks
      |> Enum.sort()
      |> Enum.map(fn {name, path} ->
        ~s(import { #{name} } from "./#{String.replace_prefix(path, "assets/js/", "")}";)
      end)

    names = hooks |> Map.keys() |> Enum.sort() |> Enum.join(", ")

    File.write!(
      "assets/js/plugin_hooks.private.js",
      Enum.join(imports, "\n") <> "\nexport const pluginHooks = {#{names}};\n"
    )

    write_tailwind_input!()

    action = if reinstall?, do: "Reinstalled", else: "Installed"

    Mix.shell().info(
      "#{action} #{length(chosen)} plugin(s): #{Enum.map_join(chosen, ", ", & &1["id"])}"
    )

    migration_count =
      Enum.count(files, fn {_from, to} ->
        not MapSet.member?(existing_destinations, to) and migration_path?(to)
      end)

    {migration_count, dependency_files != []}
  end

  defp run_mix!(args) do
    {output, status} = System.cmd("mix", args, stderr_to_stdout: true)
    Mix.shell().info(output)

    if status != 0,
      do: Mix.raise("mix #{Enum.join(args, " ")} failed; installed files remain in place")
  end

  defp valid_id?(id), do: is_binary(id) and Regex.match?(~r/^[a-z][a-z0-9_]*$/, id)

  defp migration_path?(path) do
    String.starts_with?(path, "priv/repo/migrations/") or
      String.starts_with?(path, "priv/live_positions_repo/migrations/")
  end

  defp write_tailwind_input! do
    sources =
      "lib/plugins/*"
      |> Path.wildcard()
      |> Enum.filter(&File.dir?/1)
      |> Enum.sort()
      |> Enum.map_join("\n", &~s(@source "../../#{&1}";))

    File.mkdir_p!("assets/css")
    File.write!("assets/css/app.plugins.css", ~s(@import "./app.css";\n#{sources}\n))
  end

  defp validate_path!(path) when is_binary(path) do
    parts = Path.split(path)

    if Path.type(path) != :relative or Enum.any?(parts, &(&1 in [".", "..", ""])) or
         String.contains?(path, "\\") or
         path in [
           "assets/css/app.plugins.css",
           "assets/js/plugin_hooks.private.js",
           "priv/build-sources.json"
         ] do
      Mix.raise("invalid or reserved plugin path: #{path}")
    end
  end

  defp require_source!(root, relative) do
    validate_path!(relative)
    path = Path.join(root, relative)
    unless File.regular?(path), do: Mix.raise("missing plugin source: #{relative}")
  end

  defp tree_files(root, relative) do
    root
    |> Path.join(relative)
    |> Path.join("**/*")
    |> Path.wildcard()
    |> Enum.filter(&File.regular?/1)
    |> Enum.map(fn path ->
      rel = Path.relative_to(path, root)
      {rel, rel}
    end)
  end
end
