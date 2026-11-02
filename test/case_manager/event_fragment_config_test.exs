defmodule CaseManager.EventFragmentConfigTest do
  use ExUnit.Case, async: false

  @tag :tmp_dir
  test "runtime configuration loads fragments from the mounted overlay", %{tmp_dir: tmp_dir} do
    previous_release_root = System.get_env("RELEASE_ROOT")

    on_exit(fn ->
      if previous_release_root do
        System.put_env("RELEASE_ROOT", previous_release_root)
      else
        System.delete_env("RELEASE_ROOT")
      end
    end)

    File.write!(Path.join(tmp_dir, "runtime.exs"), """
    import Config
    config :case_manager, :event_fragments, %{"log_entry" => ["Follow-up required"]}
    """)

    System.put_env("RELEASE_ROOT", tmp_dir)
    runtime_config = Config.Reader.read!("config/runtime.exs", env: :test)
    app_config = Keyword.get(runtime_config, :case_manager, [])

    assert Keyword.fetch!(app_config, :event_fragments) == %{
             "log_entry" => ["Follow-up required"]
           }
  end
end
