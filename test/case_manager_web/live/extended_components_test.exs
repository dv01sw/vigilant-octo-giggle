defmodule CaseManagerWeb.ExtendedComponentsTest do
  use ExUnit.Case, async: true
  import Phoenix.LiveViewTest
  alias CaseManagerWeb.ExtendedComponents
  alias CaseManager.CaseNationalities.CaseNationality

  describe "filter_form/1" do
    test "renders form with correct attributes" do
      fields = [:name]
      meta = %Flop.Meta{}

      html = render_component(&ExtendedComponents.filter_form/1, %{fields: fields, meta: meta})

      assert html =~ ~s(phx-change="update-filter")
      assert html =~ ~s(class="grid grid-cols-1 sm:grid-cols-2 gap-x-4 gap-y-0")
      assert html =~ ~s(phx-debounce="150")
    end

    test "renders occurred_at filter values as date strings" do
      fields = [
        occurred_at: [label: "Occurred After", type: "date", op: :>=],
        occurred_at: [label: "Occurred Before", type: "date", op: :<=]
      ]

      meta = %Flop.Meta{
        flop: %Flop{
          filters: [
            %Flop.Filter{field: :occurred_at, op: :>=, value: ~U[2024-03-10 00:00:00Z]},
            %Flop.Filter{field: :occurred_at, op: :<=, value: "2024-03-12T23:59:59"}
          ]
        }
      }

      html = render_component(&ExtendedComponents.filter_form/1, %{fields: fields, meta: meta})

      assert html =~ ~s(value="2024-03-10")
      assert html =~ ~s(value="2024-03-12")
      refute html =~ "2024-03-10T00:00:00"
      refute html =~ "2024-03-12T23:59:59"
    end
  end

  describe "nationalities_summary/1" do
    test "renders 'None' when nationalities list is empty" do
      html = render_component(&ExtendedComponents.nationalities_summary/1, %{nationalities: []})
      assert html =~ "None"
    end

    test "renders nationalities with counts" do
      nationalities = [
        %CaseNationality{country: "TN", count: 5},
        %CaseNationality{country: "SY", count: 3}
      ]

      html =
        render_component(&ExtendedComponents.nationalities_summary/1, %{
          nationalities: nationalities
        })

      assert html =~ "Tunisia"
      assert html =~ "Syria"
      assert html =~ "5"
      assert html =~ "3"
    end

    test "renders nationalities with bold text when use_bold is true" do
      nationalities = [%CaseNationality{country: "US", count: 5}]

      html =
        render_component(&ExtendedComponents.nationalities_summary/1, %{
          nationalities: nationalities,
          use_bold: true
        })

      assert html =~ ~s(font-bold\">\n      United States)
    end
  end

  describe "map/1" do
    test "renders map container when positions are provided" do
      positions = [%{lat: 51.5074, lng: -0.1278}]
      html = render_component(&ExtendedComponents.map/1, %{case_positions: positions})

      assert html =~ ~s(id="case-map")
      assert html =~ ~s(phx-hook="Mapbox")
      assert html =~ ~s(data-case-positions=)
    end

    test "does not render map container when positions are empty" do
      html = render_component(&ExtendedComponents.map/1, %{positions: []})
      refute html =~ ~s(id="case-map")
    end

    test "renders map container with empty positions when requested" do
      html =
        render_component(&ExtendedComponents.map/1, %{case_positions: [], render_empty: true})

      assert html =~ ~s(id="case-map")
      assert html =~ ~s(data-case-positions="[]")
    end
  end

  describe "theme_toggle/1" do
    test "renders theme toggle button and menu" do
      html = render_component(&ExtendedComponents.theme_toggle/1, %{})

      assert html =~ "Toggle theme"
      assert html =~ "Light"
      assert html =~ "Dark"
      assert html =~ "System"
      assert html =~ ~s(data-phx-theme="light")
      assert html =~ ~s(data-phx-theme="dark")
      assert html =~ ~s(data-phx-theme="system")
      assert html =~ "phx:set-theme"
    end
  end
end
