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
        priority: 10,
        active: true
      })

      zone_fixture(%{
        wkt_string: wkt,
        type: :srr,
        name: "TEST2",
        priority: 1,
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
      template = mail_template_fixture(%{subject: "Case {DC_ID} {SRR}", body: "LKP: {LKP}"})

      link = MailTemplates.get_mailto_link(case_struct, template)
      assert link =~ "mailto:"
      assert link =~ "subject=Case%20DC0010-2025%20TEST2"
      assert link =~ "body=LKP:%2005%C2%B0%2000'%20N,%2005%C2%B0%2000'%20E"
      assert link =~ "to=test@example.com"
      assert link =~ "cc=a@example.com,b@example.com"
    end

    test "get_mailto_link/2 generates a mailto link with all metadata" do
      # Setup zones
      wkt = "POLYGON((0 0, 0 10, 10 10, 10 0, 0 0))"
      dc = "DC0010-2025 / AP0123-2025"

      zone_fixture(%{
        wkt_string: wkt,
        primary_contacts: "test@example.com",
        secondary_contacts: "a@example.com\n b@example.com",
        type: :srr,
        name: "TEST SRR",
        active: true
      })

      zone_fixture(%{
        wkt_string: wkt,
        type: :fir,
        name: "TEST FIR",
        active: true
      })

      # Setup case and position
      case_struct =
        case_fixture(%{
          name: dc,
          boat_colors: ["red", "white"],
          boat_type: :sailing,
          pob_total: 4,
          boat_number_of_engines_running: 1
        })

      now = DateTime.utc_now() |> DateTime.truncate(:second)

      pos_attrs = %{
        case_id: case_struct.id,
        pos_geo: %Geo.Point{coordinates: {5, 5}, srid: 4326},
        timestamp: now,
        speed: 10.0,
        course: 180.0
      }

      {:ok, _position} = Positions.create_position(pos_attrs)
      case_struct = Cases.get_case!(case_struct.id)

      # Setup template
      template =
        mail_template_fixture(%{
          subject: "Case {DC_ID} / {AP_ID}",
          body:
            "LKP: {LKP}\nSOG: {SOG} ({ENGINE_STATUS})\nCOG: {COG}\nPOB: {POB}\nType: {BOAT_TYPE}\nColors: {COLORS}\nZones: {ZONES}\nTimestamp: {TIMESTAMP}\nShort IDs: {DC_ID_SHORT} and {AP_ID_SHORT}\nTime: {TIME}"
        })

      link = MailTemplates.get_mailto_link(case_struct, template)

      [_, query] = String.split(link, "?", parts: 2)
      params = URI.query_decoder(query) |> Enum.into(%{})

      assert params["to"] == "test@example.com"
      assert params["cc"] == "a@example.com,b@example.com"
      assert params["subject"] == "Case DC0010-2025 / AP0123-2025"

      body = params["body"]
      assert body =~ "LKP: 05° 00' N, 05° 00' E"
      assert body =~ "SOG: 10.0 kt"
      assert body =~ "COG: 180.0 °"
      assert body =~ "POB: 4"
      assert body =~ "Type: sailing boat"
      assert body =~ "Colors: red, white"
      assert body =~ "Zones: TEST SRR (TEST FIR)"
      assert body =~ "Timestamp: #{now}"
      assert body =~ "Short IDs: DC0010 and AP0123"

      assert body =~ "Time: #{format_time(now)}"

      refute body =~ "Engine: Engine not running"
    end

    defp setup_for_mailto_test(pos_attrs_override) do
      # Setup zone
      wkt = "POLYGON((0 0, 0 10, 10 10, 10 0, 0 0))"
      dc = "DC0010-2025"

      zone_fixture(%{
        wkt_string: wkt,
        primary_contacts: "test@example.com",
        type: :srr,
        name: "TEST SRR",
        active: true
      })

      # Setup case
      now = DateTime.utc_now() |> DateTime.truncate(:second)
      case_struct = case_fixture(%{name: dc, occurred_at: now})

      pos_attrs =
        %{
          case_id: case_struct.id,
          pos_geo: %Geo.Point{coordinates: {5, 5}, srid: 4326},
          timestamp: now
        }
        |> Map.merge(pos_attrs_override)

      {:ok, _position} = Positions.create_position(pos_attrs)
      reloaded_case = Cases.get_case!(case_struct.id)

      template =
        mail_template_fixture(%{
          subject: "Case {DC_ID}",
          body: "SOG: {SOG}\nCOG: {COG}"
        })

      %{case_struct: reloaded_case, template: template}
    end

    test "get_mailto_link/2 with nil speed" do
      %{case_struct: case_struct, template: template} =
        setup_for_mailto_test(%{speed: nil, course: 180})

      link = MailTemplates.get_mailto_link(case_struct, template)
      [_, query] = String.split(link, "?", parts: 2)
      params = URI.query_decoder(query) |> Enum.into(%{})
      body = params["body"]

      assert body =~ "SOG: Unknown"
      assert body =~ "COG: 180 °"
    end

    test "get_mailto_link/2 with 0 speed" do
      %{case_struct: case_struct, template: template} =
        setup_for_mailto_test(%{speed: 0, course: 180})

      link = MailTemplates.get_mailto_link(case_struct, template)
      [_, query] = String.split(link, "?", parts: 2)
      params = URI.query_decoder(query) |> Enum.into(%{})
      body = params["body"]

      assert body =~ "SOG: 0 kt"
      assert body =~ "COG: 180 °"
    end

    test "get_mailto_link/2 with nil course" do
      %{case_struct: case_struct, template: template} =
        setup_for_mailto_test(%{speed: 10, course: nil})

      link = MailTemplates.get_mailto_link(case_struct, template)
      [_, query] = String.split(link, "?", parts: 2)
      params = URI.query_decoder(query) |> Enum.into(%{})
      body = params["body"]

      assert body =~ "SOG: 10 kt"
      assert body =~ "COG: "
    end

    test "get_mailto_link/2 with 0 course" do
      %{case_struct: case_struct, template: template} =
        setup_for_mailto_test(%{speed: 10, course: 0})

      link = MailTemplates.get_mailto_link(case_struct, template)
      [_, query] = String.split(link, "?", parts: 2)
      params = URI.query_decoder(query) |> Enum.into(%{})
      body = params["body"]

      assert body =~ "SOG: 10 kt"
      assert body =~ "COG: 0 °"
    end

    test "get_mailto_link/2 with 0 boat_number_of_engines_running" do
      %{case_struct: case_struct, template: template} =
        setup_for_mailto_test(%{speed: 0.5, course: 180})

      # Update case to have 0 engines running
      {:ok, updated_case} = Cases.update_case(case_struct, %{boat_number_of_engines_running: 0})

      # Update template to include engine status
      template = %{template | body: "SOG: {SOG} ({ENGINE_STATUS})\nCOG: {COG}"}

      link = MailTemplates.get_mailto_link(updated_case, template)
      [_, query] = String.split(link, "?", parts: 2)
      params = URI.query_decoder(query) |> Enum.into(%{})
      body = params["body"]

      assert body =~ "SOG: 0.5 kt"
      assert body =~ "COG: 180 °"
      assert body =~ "Engine not running"
    end

    test "get_mailto_link/2 with 0 speed and engines running" do
      %{case_struct: case_struct, template: template} =
        setup_for_mailto_test(%{speed: 0.0, course: 180.0})

      # Ensure engines are running
      {:ok, updated_case} = Cases.update_case(case_struct, %{boat_number_of_engines_running: 1})

      # Update template to include engine status
      template = %{template | body: "SOG: {SOG} ({ENGINE_STATUS})\nCOG: {COG}"}

      link = MailTemplates.get_mailto_link(updated_case, template)
      [_, query] = String.split(link, "?", parts: 2)
      params = URI.query_decoder(query) |> Enum.into(%{})
      body = params["body"]

      assert body =~ "SOG: 0.0 kt"
      assert body =~ "COG: 180.0 °"
      refute body =~ "Engine: Engine not running"
    end

    test "get_mailto_link/2 includes short ID and time variables" do
      # Setup zone
      wkt = "POLYGON((0 0, 0 10, 10 10, 10 0, 0 0))"
      dc = "DC0010-2025 / AP0123-2025"

      zone_fixture(%{
        wkt_string: wkt,
        primary_contacts: "test@example.com",
        type: :srr,
        name: "TEST SRR",
        active: true
      })

      # Setup case and position
      case_struct = case_fixture(%{name: dc})

      now = DateTime.utc_now() |> DateTime.truncate(:second)

      pos_attrs = %{
        case_id: case_struct.id,
        pos_geo: %Geo.Point{coordinates: {5, 5}, srid: 4326},
        timestamp: now
      }

      {:ok, _position} = Positions.create_position(pos_attrs)
      case_struct = Cases.get_case!(case_struct.id)

      # Setup template with new variables
      template =
        mail_template_fixture(%{
          subject: "Case {DC_ID_SHORT}/{AP_ID_SHORT} at {TIME}",
          body: "DC: {DC_ID_SHORT}\nAP: {AP_ID_SHORT}\nTime: {TIME}"
        })

      link = MailTemplates.get_mailto_link(case_struct, template)
      [_, query] = String.split(link, "?", parts: 2)
      params = URI.query_decoder(query) |> Enum.into(%{})

      assert params["subject"] == "Case DC0010/AP0123 at #{format_time(now)}"

      body = params["body"]
      assert body =~ "DC: DC0010"
      assert body =~ "AP: AP0123"

      assert body =~ "Time: #{format_time(now)}"
    end

    test "get_mailto_link/2 handles case without AP ID for short variables" do
      # Setup zone
      wkt = "POLYGON((0 0, 0 10, 10 10, 10 0, 0 0))"
      dc = "DC0010-2025"

      zone_fixture(%{
        wkt_string: wkt,
        primary_contacts: "test@example.com",
        type: :srr,
        name: "TEST SRR",
        active: true
      })

      # Setup case and position
      case_struct = case_fixture(%{name: dc})

      now = DateTime.utc_now() |> DateTime.truncate(:second)

      pos_attrs = %{
        case_id: case_struct.id,
        pos_geo: %Geo.Point{coordinates: {5, 5}, srid: 4326},
        timestamp: now
      }

      {:ok, _position} = Positions.create_position(pos_attrs)
      case_struct = Cases.get_case!(case_struct.id)

      # Setup template with new variables
      template =
        mail_template_fixture(%{
          subject: "Case {DC_ID_SHORT} at {TIME}",
          body: "DC: {DC_ID_SHORT}\nAP: {AP_ID_SHORT}\nTime: {TIME}"
        })

      link = MailTemplates.get_mailto_link(case_struct, template)
      [_, query] = String.split(link, "?", parts: 2)
      params = URI.query_decoder(query) |> Enum.into(%{})

      assert params["subject"] == "Case DC0010 at #{format_time(now)}"

      body = params["body"]
      assert body =~ "DC: DC0010"
      assert body =~ "AP: "

      assert body =~ "Time: #{format_time(now)}"
    end
  end

  defp format_time(datetime) do
    time_str =
      datetime
      |> DateTime.to_time()
      |> Time.to_string()
      |> String.slice(0..4)

    "#{time_str}UTC"
  end
end
