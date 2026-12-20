defmodule CaseManagerWeb.LiveMap.ShowTest do
  use ExUnit.Case, async: true

  alias CaseManagerWeb.LiveMap.Show

  test "shows map tool errors safely" do
    for {error, message} <- [
          {%{"detail" => "API error"}, "Map tool failed. API error"},
          {"Tool error", "Map tool failed. Tool error"},
          {%{"detail" => ["unexpected"]}, "Map tool failed"},
          {:request_failed, "Map tool failed"}
        ] do
      socket = %Phoenix.LiveView.Socket{assigns: %{__changed__: %{}, flash: %{}}}

      assert {:noreply, socket} =
               Show.handle_async({:map_tool, "example"}, {:ok, {:error, error}}, socket)

      assert socket.assigns.flash["error"] == message
    end
  end

  test "answers a full tracks request with a snapshot for the browser cache" do
    socket = %Phoenix.LiveView.Socket{assigns: %{__changed__: %{}, flash: %{}}}

    assert {:noreply, socket} = Show.handle_event("request_full_tracks", %{}, socket)

    assert [["full_tracks_snapshot", %{tracks: tracks}]] =
             Phoenix.LiveView.Utils.get_push_events(socket)

    assert is_list(tracks)
  end
end
