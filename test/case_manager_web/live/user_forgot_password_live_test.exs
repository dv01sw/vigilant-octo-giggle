defmodule CaseManagerWeb.UserLive.ForgotPasswordTest do
  use CaseManagerWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  describe "Forgot password page" do
    test "renders email page", %{conn: conn} do
      {:ok, lv, html} = live(conn, ~p"/users/reset-password")

      assert html =~ "Forgot your password?"
      assert html =~ "Please contact the adminstration"
      assert has_element?(lv, ~s|a[href="#{~p"/users/log-in"}"]|, "Log in")
    end

    test "does not contain a form", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/users/reset-password")

      refute html =~ "<form"
    end

    test "contains link to log in page", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/users/reset-password")

      view |> element("a", "Log in") |> render_click()

      assert_redirect(view, ~p"/users/log-in")
    end
  end
end
