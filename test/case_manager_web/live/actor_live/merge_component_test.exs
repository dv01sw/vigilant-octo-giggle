defmodule CaseManagerWeb.ActorLive.MergeComponentTest do
  use CaseManagerWeb.ConnCase, async: true
  import Phoenix.LiveViewTest
  import CaseManager.AccountsFixtures
  alias CaseManager.Actors

  setup do
    %{user: user_fixture()}
  end

  describe "Merge component" do
    setup %{user: user} do
      {:ok, actor1} = Actors.create_actor(%{name: "Main Actor"})
      {:ok, actor2} = Actors.create_actor(%{name: "Actor to Merge"})
      {:ok, actor3} = Actors.create_actor(%{name: "Another Actor"})

      %{
        actor1: actor1,
        actor2: actor2,
        actor3: actor3,
        user: user
      }
    end

    test "displays merge form", %{conn: conn, user: user, actor1: actor1} do
      {:ok, _view, html} =
        conn
        |> log_in_user(user)
        |> live(~p"/actors/#{actor1.id}/show/merge")

      assert html =~ "Merge Actor into #{actor1.name}"
      assert html =~ "Select the actor which is a bad copy of the current actor"
    end

    test "merges selected actors", %{conn: conn, user: user, actor1: actor1, actor2: actor2} do
      {:ok, view, _html} =
        conn
        |> log_in_user(user)
        |> live(~p"/actors/#{actor1.id}/show/merge")

      # Submit the merge form
      assert view
             |> element("form")
             |> render_submit(%{
               "actor_ids" => ["#{actor2.id}"]
             })

      # Verify the merge was successful
      assert_raise Ecto.NoResultsError, fn ->
        Actors.get_actor!(actor2.id)
      end

      # Verify we're redirected to the show page
      assert_redirected(view, ~p"/actors/#{actor1.id}")
    end

    test "requires authentication", %{conn: conn, actor1: actor1} do
      assert {:error, {:redirect, %{to: path}}} = live(conn, ~p"/actors/#{actor1.id}/show/merge")
      assert path =~ ~p"/users/log_in"
    end
  end
end
