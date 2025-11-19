defmodule CaseManager.MailTemplatesTest do
  use CaseManager.DataCase

  alias CaseManager.MailTemplates

  describe "mail_templates" do
    alias CaseManager.MailTemplates.MailTemplate

    import CaseManager.MailTemplatesFixtures
    import CaseManager.CasesFixtures
    import CaseManager.ZonesFixtures

    alias CaseManager.Cases
    alias CaseManager.Positions

    @invalid_attrs %{name: nil, body: nil, subject: nil}

    test "list_mail_templates/0 returns all mail_templates" do
      mail_template = mail_template_fixture()
      assert MailTemplates.list_mail_templates() == [mail_template]
    end

    test "get_mail_template!/1 returns the mail_template with given id" do
      mail_template = mail_template_fixture()
      assert MailTemplates.get_mail_template!(mail_template.id) == mail_template
    end

    test "create_mail_template/1 with valid data creates a mail_template" do
      valid_attrs = %{name: "some name", body: "some body", subject: "some subject"}

      assert {:ok, %MailTemplate{} = mail_template} =
               MailTemplates.create_mail_template(valid_attrs)

      assert mail_template.name == "some name"
      assert mail_template.body == "some body"
      assert mail_template.subject == "some subject"
    end

    test "create_mail_template/1 with invalid data returns error changeset" do
      assert {:error, %Ecto.Changeset{}} = MailTemplates.create_mail_template(@invalid_attrs)
    end

    test "update_mail_template/2 with valid data updates the mail_template" do
      mail_template = mail_template_fixture()

      update_attrs = %{
        name: "some updated name",
        body: "some updated body",
        subject: "some updated subject"
      }

      assert {:ok, %MailTemplate{} = mail_template} =
               MailTemplates.update_mail_template(mail_template, update_attrs)

      assert mail_template.name == "some updated name"
      assert mail_template.body == "some updated body"
      assert mail_template.subject == "some updated subject"
    end

    test "update_mail_template/2 with invalid data returns error changeset" do
      mail_template = mail_template_fixture()

      assert {:error, %Ecto.Changeset{}} =
               MailTemplates.update_mail_template(mail_template, @invalid_attrs)

      assert mail_template == MailTemplates.get_mail_template!(mail_template.id)
    end

    test "delete_mail_template/1 deletes the mail_template" do
      mail_template = mail_template_fixture()
      assert {:ok, %MailTemplate{}} = MailTemplates.delete_mail_template(mail_template)

      assert_raise Ecto.NoResultsError, fn ->
        MailTemplates.get_mail_template!(mail_template.id)
      end
    end

    test "change_mail_template/1 returns a mail_template changeset" do
      mail_template = mail_template_fixture()
      assert %Ecto.Changeset{} = MailTemplates.change_mail_template(mail_template)
    end

    test "get_active_templates/0 returns only active templates ordered by priority" do
      active1 = mail_template_fixture(%{name: "active1", priority: 1, active: true})
      _inactive = mail_template_fixture(%{name: "inactive", active: false})
      active2 = mail_template_fixture(%{name: "active2", priority: 0, active: true})

      assert MailTemplates.get_active_templates() == [active2, active1]
    end

    test "format/2 formats a string with bindings" do
      string = "Hello {NAME}, from {PLACE}"
      bindings = %{"NAME" => "World", "PLACE" => "Elixir"}
      assert MailTemplates.format(string, bindings) == "Hello World, from Elixir"
    end

    test "get_mailto_link/2 generates a mailto link" do
      # Setup zone
      wkt = "POLYGON((0 0, 0 10, 10 10, 10 0, 0 0))"
      dc = "DC0010-2025"

      zone_fixture(%{
        wkt_string: wkt,
        primary_contacts: "test@example.com",
        secondary_contacts: "a@example.com\n b@example.com",
        type: :srr,
        name: "TEST SRR",
        active: true
      })

      # Setup case and position
      case_struct =
        case_fixture(%{
          name: dc
        })

      pos_attrs = %{
        case_id: case_struct.id,
        pos_geo: %Geo.Point{coordinates: {5, 5}, srid: 4326},
        timestamp: DateTime.utc_now()
      }

      {:ok, _position} = Positions.create_position(pos_attrs)
      case_struct = Cases.get_case!(case_struct.id)

      # Setup template
      template = mail_template_fixture(%{subject: "Case {DC_ID}", body: "LKP: {LKP}"})

      link = MailTemplates.get_mailto_link(case_struct, template)
      assert link =~ "mailto:"
      assert link =~ "subject=Case%20DC0010-2025"
      assert link =~ "body=LKP:%2005%C2%B0%2000'%2000%22%20N,%2005%C2%B0%2000'%2000%22%20E"
      assert link =~ "to=test@example.com"
      assert link =~ "cc=a@example.com,b@example.com"
    end
  end
end
