defmodule CaseManagerWeb.ExtendedComponentsTest do
  use ExUnit.Case, async: true
  import Phoenix.LiveViewTest
  alias CaseManagerWeb.ExtendedComponents
  alias CaseManager.CaseNationalities.CaseNationality

  test "renders one boat color badge per color" do
    html =
      render_component(&ExtendedComponents.boat_color_badges/1, %{
        colors: ["brown", "yellow"]
      })

    document = LazyHTML.from_fragment(html)
    assert Enum.count(LazyHTML.query(document, ".tag-badge")) == 2
    assert LazyHTML.text(document) =~ "Brown"
    assert LazyHTML.text(document) =~ "Yellow"
  end

  test "uses the storage filename when the original attachment name is blank" do
    assert ExtendedComponents.attachment_name(%{
             original_filename: "",
             path: "uploads/report.pdf"
           }) ==
             "report.pdf"
  end

  describe "filter_form/1" do
    test "renders form with correct attributes" do
      fields = [:name]
      meta = %Flop.Meta{}

      html = render_component(&ExtendedComponents.filter_form/1, %{fields: fields, meta: meta})

      assert html =~ ~s(phx-change="update-filter")
      assert html =~ ~s(class="grid grid-cols-1 sm:grid-cols-2 gap-x-4 gap-y-0")
      assert html =~ ~s(phx-debounce="150")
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

  describe "attachment/1" do
    test "renders image attachment with responsive sources and subtitle" do
      attachment = %{
        id: 123,
        path: "uploads/example.png",
        original_filename: "evidence-photo.png"
      }

      html = render_component(&ExtendedComponents.attachment/1, %{attachment: attachment})

      assert html =~ ~s(href="/attachments/123/file")
      assert html =~ ~s(src="/attachments/123/file?variant=thumb")

      assert html =~
               ~s(srcset="/attachments/123/file?variant=thumb 320w, /attachments/123/file?variant=medium 800w, /attachments/123/file?variant=large 1600w")

      assert html =~ ~s|sizes="(max-width: 768px) 100vw, 800px"|
      assert html =~ "evidence-photo.png"
    end

    test "renders file attachment as rounded box with document icon" do
      attachment = %{id: 456, path: "uploads/example.pdf", original_filename: "report.pdf"}

      html = render_component(&ExtendedComponents.attachment/1, %{attachment: attachment})

      assert html =~ ~s(href="/attachments/456/file")
      assert html =~ "report.pdf"
      assert html =~ "rounded-xl"
      assert html =~ "hero-document"
      refute html =~ "?variant=thumb"
    end
  end
end
