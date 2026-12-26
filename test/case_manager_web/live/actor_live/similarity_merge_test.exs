defmodule CaseManagerWeb.ActorLive.SimilarityMergeTest do
  use CaseManagerWeb.ConnCase, async: true

  import Phoenix.LiveViewTest
  import CaseManager.AccountsFixtures

  alias CaseManager.Actors

  describe "access" do
    for role <- [:readonly, :ops, :commenter, :user, :ops_admin] do
      test "denies #{role} users", %{conn: conn} do
        user = user_fixture(%{role: unquote(role)})

        assert {:error, {:redirect, %{to: path}}} =
                 conn
                 |> log_in_user(user)
                 |> live(~p"/actors/similarity-merge")

        assert path == ~p"/users/log-in"
      end
    end

    for role <- [:admin, :documentation] do
      test "allows #{role} users to merge", %{conn: conn} do
        user = user_fixture(%{role: unquote(role)})
        {:ok, keep_actor} = Actors.create_actor(%{name: "Similar Actor"})
        {:ok, remove_actor} = Actors.create_actor(%{name: "Similar Actors"})

        {:ok, view, _html} =
          conn
          |> log_in_user(user)
          |> live(~p"/actors/similarity-merge")

        assert has_element?(view, "#similarity-merge-keep-left")

        view
        |> element("#similarity-merge-keep-left")
        |> render_click()

        assert Actors.get_actor!(keep_actor.id).id == keep_actor.id
        assert Actors.get_actor(remove_actor.id) == nil
      end
    end
  end

  test "uses regular links to the actor list and both actor pages", %{conn: conn} do
    user = user_fixture(%{role: :documentation})
    {:ok, left_actor} = Actors.create_actor(%{name: "Similar Actor"})
    {:ok, right_actor} = Actors.create_actor(%{name: "Similar Actors"})

    {:ok, view, _html} =
      conn
      |> log_in_user(user)
      |> live(~p"/actors/similarity-merge")

    assert has_element?(view, ~s|a[href="/actors"]:not([data-phx-link])|, "Back to Actors")

    for actor <- [left_actor, right_actor] do
      assert has_element?(
               view,
               ~s|a[href="/actors/#{actor.id}"]:not([data-phx-link])|,
               actor.name
             )
    end
  end

  test "rejects an identical-ID merge event", %{conn: conn} do
    user = user_fixture(%{role: :admin})
    {:ok, actor} = Actors.create_actor(%{name: "Similar Actor"})

    {:ok, view, _html} =
      conn
      |> log_in_user(user)
      |> live(~p"/actors/similarity-merge")

    render_click(view, "keep_left", %{"left" => "#{actor.id}", "right" => "#{actor.id}"})

    assert Actors.get_actor!(actor.id).id == actor.id
  end

  test "keep both leaves the actors intact, and keep right retains the right-hand actor", %{
    conn: conn
  } do
    user = user_fixture(%{role: :admin})
    {:ok, left} = Actors.create_actor(%{name: "Harbour Watch"})
    {:ok, right} = Actors.create_actor(%{name: "Harbour Watches"})
    conn = log_in_user(conn, user)
    {:ok, view, _html} = live(conn, ~p"/actors/similarity-merge")

    render_click(view, "keep_both")
    assert Actors.get_actor!(left.id).id == left.id
    assert Actors.get_actor!(right.id).id == right.id

    {:ok, view, _html} = live(conn, ~p"/actors/similarity-merge")

    render_click(view, "keep_right", %{
      "left" => to_string(left.id),
      "right" => to_string(right.id)
    })

    assert Actors.get_actor(left.id) == nil
    assert Actors.get_actor!(right.id).id == right.id
  end

  test "leaves the remaining actor intact when the selected merge candidate vanished", %{
    conn: conn
  } do
    user = user_fixture(%{role: :admin})
    {:ok, left} = Actors.create_actor(%{name: "Harbour Watch"})
    {:ok, right} = Actors.create_actor(%{name: "Harbour Watches"})
    {:ok, view, _html} = conn |> log_in_user(user) |> live(~p"/actors/similarity-merge")
    assert {:ok, _} = Actors.delete_actor(right)

    render_click(view, "keep_left", %{
      "left" => to_string(left.id),
      "right" => to_string(right.id)
    })

    assert Actors.get_actor!(left.id).id == left.id
  end
end
