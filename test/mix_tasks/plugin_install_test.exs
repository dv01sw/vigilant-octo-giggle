defmodule Mix.Tasks.Plugin.InstallTest do
  use ExUnit.Case, async: false

  @moduletag :tmp_dir

  test "installs only plugins not excluded by repeated options", %{tmp_dir: dir} do
    source = Path.join(dir, "source")
    destination = Path.join(dir, "destination")
    ids = ["first", "second", "third"]

    for id <- ids do
      path = Path.join(source, "lib/plugins/#{id}/plugin.ex")
      File.mkdir_p!(Path.dirname(path))
      File.write!(path, "# #{id}")
    end

    manifest = %{"version" => 1, "plugins" => Enum.map(ids, &%{"id" => &1})}
    File.write!(Path.join(source, "plugins.json"), :json.encode(manifest))
    File.mkdir_p!(Path.join(destination, "assets/js"))

    File.cd!(destination, fn ->
      Mix.Tasks.Plugin.Install.run([
        source,
        "-a",
        "--exclude",
        "first",
        "--exclude",
        "second",
        "--no-deps",
        "--no-migrate"
      ])

      refute File.exists?("lib/plugins/first/plugin.ex")
      refute File.exists?("lib/plugins/second/plugin.ex")
      assert File.exists?("lib/plugins/third/plugin.ex")

      assert File.read!("assets/css/app.plugins.css") ==
               ~s(@import "./app.css";\n@source "../../lib/plugins/third";\n)
    end)
  end

  test "reinstalls a plugin by replacing its existing files", %{tmp_dir: dir} do
    source = Path.join(dir, "source")
    destination = Path.join(dir, "destination")
    source_plugin = Path.join(source, "lib/plugins/example/plugin.ex")

    File.mkdir_p!(Path.dirname(source_plugin))
    File.write!(source_plugin, "# first version")

    manifest = %{"version" => 1, "plugins" => [%{"id" => "example"}]}
    File.write!(Path.join(source, "plugins.json"), :json.encode(manifest))
    File.mkdir_p!(Path.join(destination, "assets/js"))

    File.cd!(destination, fn ->
      args = [source, "example", "--no-deps", "--no-migrate"]
      Mix.Tasks.Plugin.Install.run(args)
      File.write!(source_plugin, "# second version")

      assert_raise Mix.Error, ~r/conflicting destination path/, fn ->
        Mix.Tasks.Plugin.Install.run(args)
      end

      Mix.Tasks.Plugin.Install.run(args ++ ["--reinstall"])

      assert File.read!("lib/plugins/example/plugin.ex") == "# second version"
    end)
  end

  test "reinstall keeps existing migrations and installs new migrations", %{tmp_dir: dir} do
    source = Path.join(dir, "source")
    destination = Path.join(dir, "destination")
    source_plugin = Path.join(source, "lib/plugins/example/plugin.ex")
    migrations = Path.join(source, "priv/plugins/example/migrations")

    File.mkdir_p!(Path.dirname(source_plugin))
    File.write!(source_plugin, "# example")
    File.mkdir_p!(migrations)
    File.write!(Path.join(migrations, "20260101000000_plugin_first.exs"), "# first")

    manifest = %{"version" => 1, "plugins" => [%{"id" => "example"}]}
    File.write!(Path.join(source, "plugins.json"), :json.encode(manifest))
    File.mkdir_p!(Path.join(destination, "assets/js"))

    File.cd!(destination, fn ->
      args = [source, "example", "--no-deps", "--no-migrate"]
      Mix.Tasks.Plugin.Install.run(args)

      File.write!(Path.join(migrations, "20260101000000_plugin_first.exs"), "# refreshed")
      File.write!(Path.join(migrations, "20260102000000_plugin_second.exs"), "# second")
      Mix.Tasks.Plugin.Install.run(args ++ ["--reinstall"])

      assert File.read!("priv/repo/migrations/20260101000000_plugin_first.exs") == "# first"
      assert File.exists?("priv/repo/migrations/20260102000000_plugin_second.exs")
    end)
  end

  test "reinstall accepts an updated plugin dependency declaration", %{tmp_dir: dir} do
    source = Path.join(dir, "source")
    destination = Path.join(dir, "destination")
    plugin_dir = Path.join(source, "lib/plugins/example")

    File.mkdir_p!(plugin_dir)
    File.write!(Path.join(plugin_dir, "plugin.ex"), "# example")
    File.write!(Path.join(plugin_dir, "mix_deps.exs"), ~s([{:reinstall_example, "~> 1.0"}]))

    manifest = %{"version" => 1, "plugins" => [%{"id" => "example"}]}
    File.write!(Path.join(source, "plugins.json"), :json.encode(manifest))
    File.mkdir_p!(Path.join(destination, "assets/js"))
    File.cp!("mix.lock", Path.join(destination, "mix.lock"))

    File.cd!(destination, fn ->
      args = [source, "example", "--no-deps", "--no-migrate"]
      Mix.Tasks.Plugin.Install.run(args)

      File.write!(Path.join(plugin_dir, "mix_deps.exs"), ~s([{:reinstall_example, "~> 2.0"}]))
      Mix.Tasks.Plugin.Install.run(args ++ ["--reinstall"])

      assert File.read!("lib/plugins/example/mix_deps.exs") ==
               ~s([{:reinstall_example, "~> 2.0"}])
    end)
  end
end
