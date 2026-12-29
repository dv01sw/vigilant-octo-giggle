defmodule CaseManagerWeb.ActorLiveTest do
  use CaseManagerWeb.ConnCase, async: true

  import Phoenix.LiveViewTest
  import CaseManager.ActorsFixtures
  import CaseManagerWeb.LoginUtils

  @create_attrs %{name: "somexx name", type: :ngo}
  @update_attrs %{
    name: "some updated name",
    type: :frontex
  }
  @invalid_attrs %{name: nil}

  defp create_actor(_) do
    actor = actor_fixture()
    %{actor: actor}
  end

  describe "Anonymous user" do
    test "cannot lists actors", %{conn: conn} do
      {:error, _} = live(conn, ~p"/actors")
    end
  end

  describe "Index" do
    setup [:create_actor, :login]

    test "lists all actors", %{conn: conn, actor: actor} do
      {:ok, _index_live, html} = live(conn, ~p"/actors")

      assert html =~ "Listing Actors"
      assert html =~ actor.name
    end

    test "filters the actor index by name", %{conn: conn, actor: actor} do
      {:ok, matching} = CaseManager.Actors.create_actor(%{name: "Filter Coast Watch"})
      {:ok, view, _html} = live(conn, ~p"/actors")
      assert has_element?(view, "#actors-#{actor.id}")
      assert has_element?(view, "#actors-#{matching.id}")

      render_change(view, "update-filter", %{
        "filters" => %{
          "0" => %{"field" => "name", "op" => "ilike", "value" => "Filter Coast"}
        }
      })

      assert has_element?(view, "#actors-#{matching.id}")
      refute has_element?(view, "#actors-#{actor.id}")
    end

    test "saves new actor", %{conn: conn} do
      {:ok, index_live, _html} = live(conn, ~p"/actors")

      assert index_live |> element("a", "New Actor") |> render_click() =~
               "New Actor"

      assert_patch(index_live, ~p"/actors/new")

      assert index_live
             |> form("#actor-form", actor: @invalid_attrs)
             |> render_change() =~ "can&#39;t be blank"

      index_live |> form("#actor-form", actor: @invalid_attrs) |> render_submit()
      assert has_element?(index_live, "#actor-form", "can't be blank")

      assert index_live
             |> form("#actor-form", actor: @create_attrs)
             |> render_submit() =~
               "Actor created successfully"

      assert_patch(index_live, ~p"/actors")

      html = render(index_live)
      assert html =~ "Actor created successfully"
      assert html =~ "some name"
    end

    test "updates actor in listing", %{conn: conn, actor: actor} do
      {:ok, index_live, _html} = live(conn, ~p"/actors")

      assert index_live |> element("#actors-#{actor.id} a", "Edit") |> render_click() =~
               "Edit Actor"

      assert_patch(index_live, ~p"/actors/#{actor}/edit")

      assert index_live
             |> form("#actor-form", actor: @invalid_attrs)
             |> render_change() =~ "can&#39;t be blank"

      index_live |> form("#actor-form", actor: @invalid_attrs) |> render_submit()
      assert has_element?(index_live, "#actor-form", "can't be blank")

      assert index_live
             |> form("#actor-form", actor: @update_attrs)
             |> render_submit()

      assert_patch(index_live, ~p"/actors")

      html = render(index_live)
      assert html =~ "Actor updated successfully"
      assert html =~ "some updated name"
    end

    test "navigates to actor show from listing", %{conn: conn, actor: actor} do
      {:ok, index_live, _html} = live(conn, ~p"/actors")

      index_live
      |> element("#actors-#{actor.id} a", actor.name)
      |> render_click()

      assert_redirect(index_live, ~p"/actors/#{actor}")
    end
  end

  describe "PriviledgedActions" do
    setup [:create_actor, :login_admin]

    test "deletes actor in listing", %{conn: conn, actor: actor} do
      {:ok, index_live, _html} = live(conn, ~p"/actors")

      assert index_live |> element("#actors-#{actor.id} a", "Delete") |> render_click()
      refute has_element?(index_live, "#actors-#{actor.id}")
    end
  end

  describe "Show" do
    setup [:create_actor, :login]

    test "displays actor", %{conn: conn, actor: actor} do
      {:ok, _show_live, html} = live(conn, ~p"/actors/#{actor}")

      assert html =~ "Show Actor"
      assert html =~ actor.name
    end

    test "updates actor within modal", %{conn: conn, actor: actor} do
      {:ok, show_live, _html} = live(conn, ~p"/actors/#{actor}")

      assert show_live |> element("a", "Edit") |> render_click() =~
               "Edit Actor"

      assert_patch(show_live, ~p"/actors/#{actor}/show/edit")

      assert show_live
             |> form("#actor-form", actor: @invalid_attrs)
             |> render_change() =~ "can&#39;t be blank"

      assert show_live
             |> form("#actor-form", actor: @update_attrs)
             |> render_submit()

      assert_patch(show_live, ~p"/actors/#{actor}")

      html = render(show_live)
      assert html =~ "Actor updated successfully"
      assert html =~ "some updated name"
    end
  end

  describe "Merge" do
    setup [:create_actor, :login_admin]

    test "shows an error when the selected source actor has been deleted", %{
      conn: conn,
      actor: actor
    } do
      source = actor_fixture(%{name: "Source actor"})
      {:ok, view, _html} = live(conn, ~p"/actors/#{actor}/show/merge")
      assert {:ok, _} = CaseManager.Actors.delete_actor(source)

      view
      |> form("#actor-merge-form", %{"actor_ids" => to_string(source.id)})
      |> render_submit()

      assert has_element?(view, "#flash-group", "Actor not found")
      assert CaseManager.Actors.get_actor!(actor.id).name == actor.name
    end
  end

  describe "ops permissions" do
    setup [:create_actor, :login_ops]

    test "show page does not offer actor mutations", %{conn: conn, actor: actor} do
      {:ok, show_live, _html} = live(conn, ~p"/actors/#{actor}")

      refute has_element?(show_live, "#actor-edit-link")
      refute has_element?(show_live, "#actor-merge-link")
    end

    @tag capture_log: true
    test "forged edit submission does not update an actor", %{conn: conn, actor: actor} do
      {:ok, show_live, _html} = live(conn, ~p"/actors/#{actor}")

      render_patch(show_live, ~p"/actors/#{actor}/show/edit")

      show_live
      |> form("#actor-form", actor: @update_attrs)
      |> render_submit()

      assert CaseManager.Actors.get_actor!(actor.id).name == actor.name
    end
  end
end
