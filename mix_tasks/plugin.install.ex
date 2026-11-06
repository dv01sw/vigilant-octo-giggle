defmodule Mix.Tasks.Plugin.Install do
  use Mix.Task

  @shortdoc "Install one or all plugins from a Git repository"
  @moduledoc """
  Installs declared plugin code, tests, assets, and migrations into this app.

      mix plugin.install GIT_REPO PLUGIN_NAME
      mix plugin.install GIT_REPO -a
      mix plugin.install GIT_REPO -a --exclude PLUGIN_NAME
      mix plugin.install GIT_REPO -a --yes

  With no plugin name, all plugins are installed. A local Git checkout is accepted
  as GIT_REPO, so distribution builds can use their pinned plugin submodule.
  The task offers to run pending migrations after installation. `--yes` runs
  them without prompting; `--no-migrate` skips them for build pipelines.
  Plugin Mix dependencies are fetched automatically. `--no-deps --no-migrate`
  defers dependency fetching and migrations to the caller.
  Existing destination files are never overwritten. The ignored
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
          exclude: [:string, :keep]
        ],
        aliases: [a: :all, y: :yes]
      )

    if invalid != [] or positional == [] or length(positional) > 2 or
         (opts[:all] && length(positional) == 2) do
      Mix.raise(
        "usage: mix plugin.install GIT_REPO [PLUGIN_NAME | -a] [--exclude NAME] [--yes | --no-migrate]"
      )
    end

    if opts[:yes] && opts[:no_migrate], do: Mix.raise("--yes and --no-migrate conflict")
    if opts[:no_deps] && !opts[:no_migrate], do: Mix.raise("--no-deps requires --no-migrate")
    excluded = Keyword.get_values(opts, :exclude)
    if excluded != [] and opts[:all] != true, do: Mix.raise("--exclude requires -a")

    [repo | selection] = positional
    temp = Path.join(System.tmp_dir!(), "ccm-plugins-#{System.unique_integer([:positive])}")

    source =
      if File.dir?(repo) do
        Path.expand(repo)
      else
        {output, status} =
          System.cmd("git", ["clone", "--quiet", repo, temp], stderr_to_stdout: true)

        if status != 0, do: Mix.raise("cannot clone plugin repository: #{output}")
        temp
      end

    try do
      {migration_count, new_dependencies?} = install(source, List.first(selection), excluded)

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
      if source == temp, do: File.rm_rf!(temp)
    end
  end

  defp install(source, selected, excluded) do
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

    for {from, to} <- files do
      validate_path!(from)
      validate_path!(to)
      require_source!(source, from)
      if File.exists?(to), do: Mix.raise("conflicting destination path: #{to}")
    end

    dependency_files =
      for {from, _to} <- files,
          Regex.match?(~r|^lib/plugins/[^/]+/mix_deps\.exs$|, from),
          do: Path.join(source, from)

    CaseManager.PluginDependencies.merge(
      [],
      CaseManager.PluginDependencies.files() ++ dependency_files
    )

    CaseManager.PluginDependencies.merge(Mix.Project.config()[:deps], dependency_files)

    if dependency_files != [] do
      lockfile = CaseManager.PluginDependencies.lockfile()
      File.mkdir_p!(Path.dirname(lockfile))
      unless File.exists?(lockfile), do: File.cp!("mix.lock", lockfile)
    end

    for {from, to} <- files do
      File.mkdir_p!(Path.dirname(to))
      File.cp!(Path.join(source, from), to)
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

    Mix.shell().info(
      "Installed #{length(chosen)} plugin(s): #{Enum.map_join(chosen, ", ", & &1["id"])}"
    )

    migration_count =
      Enum.count(files, fn {_from, to} ->
        String.starts_with?(to, "priv/repo/migrations/") or
          String.starts_with?(to, "priv/live_positions_repo/migrations/")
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

  defp validate_path!(path) when is_binary(path) do
    parts = Path.split(path)

    if Path.type(path) != :relative or Enum.any?(parts, &(&1 in [".", "..", ""])) or
         String.contains?(path, "\\") or
         path in ["assets/js/plugin_hooks.private.js", "priv/build-sources.json"] do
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
