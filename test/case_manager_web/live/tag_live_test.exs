defmodule CaseManagerWeb.TagLiveTest do
  use CaseManagerWeb.ConnCase

  import Phoenix.LiveViewTest
  import CaseManager.TagsFixtures
  import CaseManagerWeb.LoginUtils

  @create_attrs %{
    name: "some name",
    comment: "some comment",
    color: "gray"
  }
  @update_attrs %{
    name: "some updated name",
    comment: "some updated comment",
    color: "red"
  }
  @invalid_attrs %{
    name: nil,
    comment: nil,
    color: nil
  }

  defp create_tag(_) do
    tag = tag_fixture()
    %{tag: tag}
  end

  describe "Anonymous user" do
    test "cannot lists tags", %{conn: conn} do
      {:error, _} = live(conn, ~p"/tags")
    end
  end

  describe "Index" do
    setup [:create_tag, :login_admin]

    test "lists all tags", %{conn: conn, tag: tag} do
      {:ok, _index_live, html} = live(conn, ~p"/tags")

      assert html =~ "Listing Tags"
      assert html =~ tag.name
    end

    test "saves new tag", %{conn: conn} do
      {:ok, index_live, _html} = live(conn, ~p"/tags")

      assert index_live |> element("a", "New Tag") |> render_click() =~
               "New Tag"

      assert_patch(index_live, ~p"/tags/new")

      assert index_live
             |> form("#tag-form", tag: @invalid_attrs)
             |> render_change() =~ "can&#39;t be blank"

      assert index_live
             |> form("#tag-form", tag: @create_attrs)
             |> render_submit()

      assert_patch(index_live, ~p"/tags")

      html = render(index_live)
      assert html =~ "Tag created successfully"
      assert html =~ "some name"
    end

    test "shows error when color is missing on submit", %{conn: conn} do
      {:ok, index_live, _html} = live(conn, ~p"/tags")

      index_live |> element("a", "New Tag") |> render_click()
      assert_patch(index_live, ~p"/tags/new")

      html =
        index_live
        |> form("#tag-form", tag: %{name: "Valid Name", comment: "", color: ""})
        |> render_submit()

      assert html =~ "can&#39;t be blank"
    end

    test "updates tag in listing", %{conn: conn, tag: tag} do
      {:ok, index_live, _html} = live(conn, ~p"/tags")

      assert index_live |> element("#loaded_resources-#{tag.id} a", "Edit") |> render_click() =~
               "Edit Tag"

      assert_patch(index_live, ~p"/tags/#{tag}/edit")

      assert index_live
             |> form("#tag-form", tag: @invalid_attrs)
             |> render_change() =~ "can&#39;t be blank"

      assert index_live
             |> form("#tag-form", tag: @update_attrs)
             |> render_submit()

      assert_patch(index_live, ~p"/tags")

      html = render(index_live)
      assert html =~ "Tag updated successfully"
      assert html =~ "some updated name"
    end

    test "deletes tag in listing", %{conn: conn, tag: tag} do
      {:ok, index_live, _html} = live(conn, ~p"/tags")

      assert index_live |> element("#loaded_resources-#{tag.id} a", "Delete") |> render_click()
      refute has_element?(index_live, "#loaded_resources-#{tag.id}")
    end
  end

  describe "Unpriviledged Show" do
    setup [:create_tag, :login]

    test "displays tag", %{conn: conn, tag: tag} do
      {:ok, _show_live, html} = live(conn, ~p"/tags/#{tag}")

      assert html =~ "Show Tag"
      assert html =~ tag.name
    end

    test "cannot edit tag", %{conn: conn, tag: tag} do
      {:error, {:live_redirect, _details}} =
        live(conn, ~p"/tags/#{tag}/show/edit")
    end
  end

  describe "Readonly authorization" do
    setup [:login_readonly]

    test "cannot open the new tag modal via live patch", %{conn: conn} do
      {:ok, index_live, _html} = live(conn, ~p"/tags")

      assert render_patch(index_live, ~p"/tags/new") =~ "You do not have permission"
      refute has_element?(index_live, "#tag-modal")
    end
  end

  describe "Delete authorization" do
    setup [:create_tag]

    for role <- [:readonly, :user, :commenter] do
      @role role

      test "#{role} cannot delete tag via direct event", %{conn: conn, tag: tag} do
        %{conn: conn} = login_as(%{conn: conn}, @role)
        {:ok, index_live, _html} = live(conn, ~p"/tags")

        assert render_click(index_live, "delete", %{"id" => tag.id}) =~
                 "You do not have permission"

        assert CaseManager.Tags.get_tag!(tag.id)
      end
    end

    for role <- [:documentation, :admin, :ops_admin] do
      @role role

      test "#{role} can delete tag via direct event", %{conn: conn, tag: tag} do
        %{conn: conn} = login_as(%{conn: conn}, @role)
        {:ok, index_live, _html} = live(conn, ~p"/tags")

        render_click(index_live, "delete", %{"id" => tag.id})

        assert_raise Ecto.NoResultsError, fn -> CaseManager.Tags.get_tag!(tag.id) end
      end
    end
  end

  describe "Ops authorization" do
    setup [:create_tag, :login_ops]

    test "cannot list tags", %{conn: conn} do
      assert {:error, {:live_redirect, %{to: "/"}}} = live(conn, ~p"/tags")
    end

    test "cannot show a tag", %{conn: conn, tag: tag} do
      assert {:error, {:live_redirect, %{to: "/"}}} = live(conn, ~p"/tags/#{tag}")
    end
  end

  describe "Show" do
    setup [:create_tag, :login_admin]

    test "displays tag", %{conn: conn, tag: tag} do
      {:ok, _show_live, html} = live(conn, ~p"/tags/#{tag}")

      assert html =~ "Show Tag"
      assert html =~ tag.name
    end

    test "updates tag within modal", %{conn: conn, tag: tag} do
      {:ok, show_live, _html} = live(conn, ~p"/tags/#{tag}")

      assert show_live |> element("a", "Edit") |> render_click() =~
               "Edit Tag"

      assert_patch(show_live, ~p"/tags/#{tag}/show/edit")

      assert show_live
             |> form("#tag-form", tag: @invalid_attrs)
             |> render_change() =~ "can&#39;t be blank"

      assert show_live
             |> form("#tag-form", tag: @update_attrs)
             |> render_submit()

      assert_patch(show_live, ~p"/tags/#{tag}")

      html = render(show_live)
      assert html =~ "Tag updated successfully"
      assert html =~ "some updated name"
    end

    test "accesses merge tool", %{conn: conn, tag: tag} do
      {:ok, show_live, _html} = live(conn, ~p"/tags/#{tag}")

      assert show_live |> element("a", "Enter Merge tool") |> render_click() =~
               "Merge Tag into #{tag.name}"

      assert_patch(show_live, ~p"/tags/#{tag}/show/merge")
    end

    test "accesses merge tool directly", %{conn: conn, tag: tag} do
      {:ok, _show_live, html} = live(conn, ~p"/tags/#{tag}/show/merge")
      assert html =~ "Merge Tag into #{tag.name}"
    end

    test "merges the selected tag into the current tag", %{conn: conn, tag: tag} do
      source = tag_fixture(%{name: "Source tag"})
      {:ok, view, _html} = live(conn, ~p"/tags/#{tag}/show/merge")

      view
      |> form("form[phx-submit=merge]", %{"tag_ids" => to_string(source.id)})
      |> render_submit()

      assert_raise Ecto.NoResultsError, fn -> CaseManager.Tags.get_tag!(source.id) end
      assert CaseManager.Tags.get_tag!(tag.id).name == tag.name
    end

    test "keeps the target tag when the selected source has been deleted", %{conn: conn, tag: tag} do
      source = tag_fixture(%{name: "Source tag"})
      {:ok, view, _html} = live(conn, ~p"/tags/#{tag}/show/merge")
      assert {:ok, _} = CaseManager.Tags.delete_tag(source)

      view
      |> form("form[phx-submit=merge]", %{"tag_ids" => to_string(source.id)})
      |> render_submit()

      assert has_element?(view, "#flash-group", "Tag not found")
      assert CaseManager.Tags.get_tag!(tag.id).name == tag.name
    end
  end
end
