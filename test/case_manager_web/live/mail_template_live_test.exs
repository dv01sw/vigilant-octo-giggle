defmodule CaseManagerWeb.MailTemplateLiveTest do
  use CaseManagerWeb.ConnCase

  import Phoenix.LiveViewTest
  import CaseManager.MailTemplatesFixtures
  import CaseManagerWeb.LoginUtils

  @create_attrs %{name: "some name", body: "some body", subject: "some subject"}
  @update_attrs %{
    name: "some updated name",
    body: "some updated body",
    subject: "some updated subject"
  }
  @invalid_attrs %{name: nil, body: nil, subject: nil}

  defp create_mail_template(_) do
    mail_template = mail_template_fixture()
    %{mail_template: mail_template}
  end

  describe "Readonly authorization" do
    setup [:create_mail_template, :login_readonly]

    test "cannot list mail templates", %{conn: conn} do
      {:error, _} = live(conn, ~p"/mail_templates")
    end

    test "cannot show mail template", %{conn: conn, mail_template: mail_template} do
      {:error, _} = live(conn, ~p"/mail_templates/#{mail_template}")
    end
  end

  describe "Anonymous user" do
    test "cannot lists templates", %{conn: conn} do
      {:error, _} = live(conn, ~p"/mail_templates")
    end
  end

  describe "Read-only mail template access" do
    setup [:create_mail_template]

    for role <- [:documentation, :user, :commenter] do
      @role role

      test "#{role} cannot open the new mail template modal via live patch", %{conn: conn} do
        %{conn: conn} = login_as(%{conn: conn}, @role)
        {:ok, index_live, _html} = live(conn, ~p"/mail_templates")

        assert render_patch(index_live, ~p"/mail_templates/new") =~ "You do not have permission"
        refute has_element?(index_live, "#mail_template-modal")
      end

      test "#{role} cannot open the edit mail template modal via live patch", %{
        conn: conn,
        mail_template: mail_template
      } do
        %{conn: conn} = login_as(%{conn: conn}, @role)
        {:ok, index_live, _html} = live(conn, ~p"/mail_templates")

        assert render_patch(index_live, ~p"/mail_templates/#{mail_template}/edit") =~
                 "You do not have permission"

        refute has_element?(index_live, "#mail_template-modal")
      end

      test "#{role} cannot delete mail template via direct event", %{
        conn: conn,
        mail_template: mail_template
      } do
        %{conn: conn} = login_as(%{conn: conn}, @role)
        {:ok, index_live, _html} = live(conn, ~p"/mail_templates")

        assert render_click(index_live, "delete", %{"id" => mail_template.id}) =~
                 "You do not have permission"

        assert CaseManager.MailTemplates.get_mail_template!(mail_template.id)
      end
    end
  end

  describe "Ops authorization" do
    setup [:create_mail_template, :login_ops]

    test "cannot list mail templates", %{conn: conn} do
      assert {:error, {:live_redirect, %{to: "/"}}} = live(conn, ~p"/mail_templates")
    end

    test "cannot show a mail template", %{conn: conn, mail_template: mail_template} do
      assert {:error, {:live_redirect, %{to: "/"}}} =
               live(conn, ~p"/mail_templates/#{mail_template}")
    end
  end

  describe "Index" do
    setup [:create_mail_template, :login_admin]

    test "lists all mail_templates", %{conn: conn, mail_template: mail_template} do
      {:ok, _index_live, html} = live(conn, ~p"/mail_templates")

      assert html =~ "Listing Mail templates"
      assert html =~ mail_template.name
    end

    test "saves new mail_template", %{conn: conn} do
      {:ok, index_live, _html} = live(conn, ~p"/mail_templates")

      assert index_live |> element("a", "New Mail template") |> render_click() =~
               "New Mail template"

      assert_patch(index_live, ~p"/mail_templates/new")

      assert index_live
             |> form("#mail_template-form", mail_template: @invalid_attrs)
             |> render_change() =~ "can&#39;t be blank"

      index_live |> form("#mail_template-form", mail_template: @invalid_attrs) |> render_submit()
      assert has_element?(index_live, "#mail_template-form", "can't be blank")

      assert index_live
             |> form("#mail_template-form", mail_template: @create_attrs)
             |> render_submit()

      assert_patch(index_live, ~p"/mail_templates")

      html = render(index_live)
      assert html =~ "Mail template created successfully"
      assert html =~ "some name"
    end

    test "updates mail_template in listing", %{conn: conn, mail_template: mail_template} do
      {:ok, index_live, _html} = live(conn, ~p"/mail_templates")

      assert index_live
             |> element("#loaded_resources-#{mail_template.id} a", "Edit")
             |> render_click() =~
               "Edit Mail template"

      assert_patch(index_live, ~p"/mail_templates/#{mail_template}/edit")

      assert index_live
             |> form("#mail_template-form", mail_template: @invalid_attrs)
             |> render_change() =~ "can&#39;t be blank"

      index_live |> form("#mail_template-form", mail_template: @invalid_attrs) |> render_submit()
      assert has_element?(index_live, "#mail_template-form", "can't be blank")

      assert index_live
             |> form("#mail_template-form", mail_template: @update_attrs)
             |> render_submit()

      assert_patch(index_live, ~p"/mail_templates")

      html = render(index_live)
      assert html =~ "Mail template updated successfully"
      assert html =~ "some updated name"
    end

    test "deletes mail_template in listing", %{conn: conn, mail_template: mail_template} do
      {:ok, index_live, _html} = live(conn, ~p"/mail_templates")

      assert index_live
             |> element("#loaded_resources-#{mail_template.id} a", "Delete")
             |> render_click()

      refute has_element?(index_live, "#loaded_resources-#{mail_template.id}")
    end
  end

  describe "Unpriviledged Show" do
    setup [:create_mail_template, :login]

    test "displays mail_template", %{conn: conn, mail_template: mail_template} do
      {:ok, _show_live, html} = live(conn, ~p"/mail_templates/#{mail_template}")

      assert html =~ "Mail template"
      assert html =~ mail_template.name
    end

    test "cannot edit mail_template", %{conn: conn, mail_template: mail_template} do
      {:error, {:live_redirect, _details}} =
        live(conn, ~p"/mail_templates/#{mail_template}/show/edit")
    end
  end

  describe "Show" do
    setup [:create_mail_template, :login_admin]

    test "displays mail_template", %{conn: conn, mail_template: mail_template} do
      {:ok, _show_live, html} = live(conn, ~p"/mail_templates/#{mail_template}")

      assert html =~ "Show Mail template"
      assert html =~ mail_template.name
    end

    test "updates mail_template within modal", %{conn: conn, mail_template: mail_template} do
      {:ok, show_live, _html} = live(conn, ~p"/mail_templates/#{mail_template}")

      assert show_live |> element("a", "Edit") |> render_click() =~
               "Edit Mail template"

      assert_patch(show_live, ~p"/mail_templates/#{mail_template}/show/edit")

      assert show_live
             |> form("#mail_template-form", mail_template: @invalid_attrs)
             |> render_change() =~ "can&#39;t be blank"

      assert show_live
             |> form("#mail_template-form", mail_template: @update_attrs)
             |> render_submit()

      assert_patch(show_live, ~p"/mail_templates/#{mail_template}")

      html = render(show_live)
      assert html =~ "Mail template updated successfully"
      assert html =~ "some updated name"
    end
  end

  describe "Delete authorization" do
    setup [:create_mail_template]

    for role <- [:admin, :ops_admin] do
      @role role

      test "#{role} can delete mail template via direct event", %{
        conn: conn,
        mail_template: mail_template
      } do
        %{conn: conn} = login_as(%{conn: conn}, @role)
        {:ok, index_live, _html} = live(conn, ~p"/mail_templates")

        render_click(index_live, "delete", %{"id" => mail_template.id})

        assert_raise Ecto.NoResultsError, fn ->
          CaseManager.MailTemplates.get_mail_template!(mail_template.id)
        end
      end
    end
  end
end
