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
    end)
  end
end
