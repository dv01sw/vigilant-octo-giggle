defmodule CaseManagerWeb.AttachmentLiveTest do
  use CaseManagerWeb.ConnCase

  import Phoenix.LiveViewTest
  import CaseManager.AttachmentsFixtures
  import CaseManagerWeb.LoginUtils

  @create_attrs %{path: "some path"}
  @update_attrs %{path: "some updated path"}
  @invalid_attrs %{path: nil}
  defp create_attachment(_) do
    attachment = attachment_fixture()

    %{attachment: attachment}
  end

  describe "Anonymous user" do
    setup [:create_attachment]

    test "cannot list attachments", %{conn: conn} do
      {:error, _} = live(conn, ~p"/attachment")
    end
  end

  describe "Index" do
    setup [:create_attachment, :login_admin]

    test "lists all attachment", %{conn: conn, attachment: attachment} do
      {:ok, _index_live, html} = live(conn, ~p"/attachment")

      assert html =~ "Listing Attachment"
      assert html =~ attachment.path
    end

    test "saves new attachment", %{conn: conn} do
      {:ok, index_live, _html} = live(conn, ~p"/attachment")

      assert {:ok, form_live, _} =
               index_live
               |> element("a", "New Attachment")
               |> render_click()
               |> follow_redirect(conn, ~p"/attachment/new")

      assert render(form_live) =~ "New Attachment"

      assert form_live
             |> form("#attachment-form", attachment: @invalid_attrs)
             |> render_change() =~ "can&#39;t be blank"

      form_live |> form("#attachment-form", attachment: @invalid_attrs) |> render_submit()
      assert has_element?(form_live, "#attachment-form", "can't be blank")

      assert {:ok, index_live, _html} =
               form_live
               |> form("#attachment-form", attachment: @create_attrs)
               |> render_submit()
               |> follow_redirect(conn, ~p"/attachment")

      html = render(index_live)
      assert html =~ "Attachment created successfully"
      assert html =~ "some path"
    end

    test "updates attachment in listing", %{conn: conn, attachment: attachment} do
      {:ok, index_live, _html} = live(conn, ~p"/attachment")

      assert {:ok, form_live, _html} =
               index_live
               |> element("#attachment_collection-#{attachment.id} a", "Edit")
               |> render_click()
               |> follow_redirect(conn, ~p"/attachment/#{attachment}/edit")

      assert render(form_live) =~ "Edit Attachment"

      assert form_live
             |> form("#attachment-form", attachment: @invalid_attrs)
             |> render_change() =~ "can&#39;t be blank"

      form_live |> form("#attachment-form", attachment: @invalid_attrs) |> render_submit()
      assert has_element?(form_live, "#attachment-form", "can't be blank")

      assert {:ok, index_live, _html} =
               form_live
               |> form("#attachment-form", attachment: @update_attrs)
               |> render_submit()
               |> follow_redirect(conn, ~p"/attachment")

      html = render(index_live)
      assert html =~ "Attachment updated successfully"
      assert html =~ "some updated path"
    end

    test "deletes attachment in listing", %{conn: conn, attachment: attachment} do
      {:ok, index_live, _html} = live(conn, ~p"/attachment")

      assert index_live
             |> element("#attachment_collection-#{attachment.id} a", "Delete")
             |> render_click()

      refute has_element?(index_live, "#attachment-#{attachment.id}")
    end
  end

  describe "Show" do
    setup [:create_attachment, :login_admin]

    test "displays attachment", %{conn: conn, attachment: attachment} do
      {:ok, _show_live, html} = live(conn, ~p"/attachment/#{attachment}")

      assert html =~ "Show Attachment"
      assert html =~ attachment.path
    end

    test "updates attachment and returns to show", %{conn: conn, attachment: attachment} do
      {:ok, show_live, _html} = live(conn, ~p"/attachment/#{attachment}")

      assert {:ok, form_live, _} =
               show_live
               |> element("a", "Edit")
               |> render_click()
               |> follow_redirect(conn, ~p"/attachment/#{attachment}/edit?return_to=show")

      assert render(form_live) =~ "Edit Attachment"

      assert form_live
             |> form("#attachment-form", attachment: @invalid_attrs)
             |> render_change() =~ "can&#39;t be blank"

      assert {:ok, show_live, _html} =
               form_live
               |> form("#attachment-form", attachment: @update_attrs)
               |> render_submit()
               |> follow_redirect(conn, ~p"/attachment/#{attachment}")

      html = render(show_live)
      assert html =~ "Attachment updated successfully"
      assert html =~ "some updated path"
    end
  end
end
