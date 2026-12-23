defmodule CaseManagerWeb.ActorLive.MergeComponentTest do
  use CaseManagerWeb.ConnCase, async: true
  import Phoenix.LiveViewTest
  import CaseManager.AccountsFixtures
  import CaseManagerWeb.LoginUtils
  alias CaseManager.Actors

  setup do
    %{user: user_fixture(%{role: :admin})}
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
      assert html =~ "Select the actor which"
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

    test "shows a validation error when merging an actor into itself", %{
      conn: conn,
      user: user,
      actor1: actor1
    } do
      {:ok, view, _html} =
        conn
        |> log_in_user(user)
        |> live(~p"/actors/#{actor1.id}/show/merge")

      view
      |> element("#actor-merge-form")
      |> render_submit(%{"actor_ids" => to_string(actor1.id)})

      assert has_element?(view, "#actor-merge-form p", "Cannot merge an actor with itself")
      assert Actors.get_actor!(actor1.id).name == actor1.name
    end

    test "requires authentication", %{conn: conn, actor1: actor1} do
      assert {:error, {:redirect, %{to: path}}} = live(conn, ~p"/actors/#{actor1.id}/show/merge")
      assert path =~ ~p"/users/log-in"
    end
  end

  describe "permissions" do
    setup do
      {:ok, actor1} = Actors.create_actor(%{name: "Main Actor"})
      {:ok, actor2} = Actors.create_actor(%{name: "Actor to Merge"})

      %{
        actor1: actor1,
        actor2: actor2
      }
    end

    test "allows documentation user to merge actors", %{
      conn: conn,
      actor1: actor1,
      actor2: actor2
    } do
      %{conn: conn} = login_docs(%{conn: conn})

      {:ok, view, _html} =
        conn
        |> live(~p"/actors/#{actor1.id}/show/merge")

      assert view
             |> element("form")
             |> render_submit(%{
               "actor_ids" => ["#{actor2.id}"]
             })

      assert_redirected(view, ~p"/actors/#{actor1.id}")
    end

    test "allows ops_admin user to merge actors", %{conn: conn, actor1: actor1, actor2: actor2} do
      %{conn: conn} = login_ops_admin(%{conn: conn})

      {:ok, view, _html} =
        conn
        |> live(~p"/actors/#{actor1.id}/show/merge")

      assert view
             |> element("form")
             |> render_submit(%{
               "actor_ids" => ["#{actor2.id}"]
             })

      assert_redirected(view, ~p"/actors/#{actor1.id}")
    end

    test "denies user role from merging actors", %{conn: conn, actor1: actor1} do
      user = user_fixture(%{role: :user})

      assert {:error, {:live_redirect, %{to: "/", flash: %{"error" => _msg}}}} =
               conn
               |> log_in_user(user)
               |> live(~p"/actors/#{actor1.id}/show/merge")
    end

    test "denies readonly role from merging actors", %{conn: conn, actor1: actor1} do
      user = user_fixture(%{role: :readonly})

      assert {:error, {:live_redirect, %{to: "/", flash: %{"error" => _msg}}}} =
               conn
               |> log_in_user(user)
               |> live(~p"/actors/#{actor1.id}/show/merge")
    end
  end
end
