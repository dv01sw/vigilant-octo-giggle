defmodule CaseManagerWeb.UserLive.ProfileTest do
  use CaseManagerWeb.ConnCase, async: true

  import Phoenix.LiveViewTest
  import CaseManager.AccountsFixtures

  alias CaseManager.Accounts

  describe "update profile form" do
    setup %{conn: conn} do
      user = user_fixture()
      %{conn: log_in_user(conn, user), user: user}
    end

    test "updates the user name and color", %{conn: conn, user: user} do
      new_name = "New Name"
      new_color = "#ff0000"

      {:ok, lv, _html} = live(conn, ~p"/users/profile")

      result =
        lv
        |> form("#generic_form", %{
          "user" => %{"name" => new_name, "color" => new_color}
        })
        |> render_submit()

      assert result =~ "New Name"
      assert result =~ "Profile updated successfully"

      updated_user = Accounts.get_user!(user.id)
      assert updated_user.name == new_name
      assert updated_user.color == new_color
    end

    test "rejects a blank profile name without persisting it", %{conn: conn, user: user} do
      {:ok, view, _html} = live(conn, ~p"/users/profile")

      form(view, "#generic_form", user: %{name: ""}) |> render_change()
      assert has_element?(view, "#generic_form", "can't be blank")
      form(view, "#generic_form", user: %{name: ""}) |> render_submit()

      assert Accounts.get_user!(user.id).name == user.name
    end
  end
end
