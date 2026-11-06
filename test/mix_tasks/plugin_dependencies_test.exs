defmodule CaseManager.PluginDependenciesTest do
  use ExUnit.Case, async: true

  alias CaseManager.PluginDependencies

  @moduletag :tmp_dir

  test "merges plugin dependencies and deduplicates identical declarations", %{tmp_dir: dir} do
    first = Path.join(dir, "first.exs")
    second = Path.join(dir, "second.exs")
    File.write!(first, ~s([{:example, "~> 1.0"}]))
    File.write!(second, ~s([{:example, "~> 1.0"}, {:other, "~> 2.0"}]))

    assert PluginDependencies.merge([{:core, "~> 1.0"}], [first, second]) == [
             {:core, "~> 1.0"},
             {:example, "~> 1.0"},
             {:other, "~> 2.0"}
           ]
  end

  test "rejects conflicting declarations before installation", %{tmp_dir: dir} do
    file = Path.join(dir, "plugin.exs")
    File.write!(file, ~s([{:example, "~> 2.0"}]))

    assert_raise Mix.Error, ~r/conflicting dependency :example/, fn ->
      PluginDependencies.merge([{:example, "~> 1.0"}], [file])
    end
  end

  test "rejects malformed dependency files", %{tmp_dir: dir} do
    file = Path.join(dir, "plugin.exs")
    File.write!(file, ":not_a_list")

    assert_raise Mix.Error, ~r/must return a list/, fn ->
      PluginDependencies.merge([], [file])
    end
  end
end
