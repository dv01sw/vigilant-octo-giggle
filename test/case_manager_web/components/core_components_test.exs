defmodule CaseManagerWeb.CoreComponentsTest do
  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest

  alias CaseManagerWeb.CoreComponents

  test "a split button renders the primary action and secondary choices" do
    html =
      render_component(&CoreComponents.split_button/1, %{
        id: "save-actions",
        actions: [{"Save case", "#save"}, {"Save and close", "#close"}]
      })

    assert has_selector?(html, "#save-actions a[href='#save'] button")
    assert has_selector?(html, "#save-actions-menu a[href='#close']")
  end

  test "a single action renders without a dropdown" do
    html =
      render_component(&CoreComponents.split_button/1, %{
        id: "save-actions",
        title: "Save case",
        actions: [{"Save", "#save"}]
      })

    assert has_selector?(html, "a[href='#save'] button")
    refute has_selector?(html, "#save-actions-menu")
  end

  test "hidden inputs keep the submitted value" do
    html =
      render_component(&CoreComponents.input/1, %{
        type: "hidden",
        id: "case-id",
        name: "case_id",
        value: "example"
      })

    assert has_selector?(html, "#case-id[type=hidden][name=case_id][value=example]")
  end

  test "radio groups render options with the current value selected" do
    html =
      render_component(&CoreComponents.input/1, %{
        type: "radiogroup",
        id: "case-status",
        name: "status",
        value: "closed",
        options: ["open", "closed"]
      })

    assert has_selector?(html, "input[type=radio][value=closed][checked]")
    assert has_selector?(html, "input[type=radio][value=open]:not([checked])")
  end

  test "button groups submit a selected option as a form value" do
    html =
      render_component(&CoreComponents.input/1, %{
        type: "button_group",
        id: "case-status",
        name: "status",
        value: "closed",
        options: [{"open", "Open", "hero-folder-open"}, {"closed", "Closed"}, "pending"]
      })

    assert has_selector?(html, "input[name=status][value=closed][checked]")
    assert has_selector?(html, "label:has(#case-status_open) .hero-folder-open")
    assert has_selector?(html, "input[name=status][value=pending]:not([checked])")
  end

  test "color palette exposes the selected color" do
    html =
      render_component(&CoreComponents.input/1, %{
        type: "color_palette",
        id: "tag-color",
        name: "color",
        value: "red"
      })

    assert has_selector?(html, "input[name=color][value=red][checked]")
  end

  test "a radio input is checked when selected" do
    html =
      render_component(&CoreComponents.input/1, %{
        type: "radio",
        id: "selected-radio",
        name: "choice",
        value: "yes",
        checked: true
      })

    assert has_selector?(html, "#selected-radio[type=radio][value=yes][checked]")
  end

  test "translates each validation error for the requested field" do
    errors = [
      title: {"can't be blank", []},
      body: {"is too short", []},
      title: {"should be at least %{count} character(s)", [count: 3]}
    ]

    assert ["can't be blank", "should be at least 3 character(s)"] =
             CoreComponents.translate_errors(errors, :title)
  end

  test "renders a Material Design icon from its class" do
    html = render_component(&CoreComponents.icon/1, %{name: "mdi-map", class: "size-5"})
    assert has_selector?(html, ".mdi-map.size-5")
  end

  test "handles empty Markdown content" do
    html = render_component(&CoreComponents.markdown/1, %{text: nil})
    assert LazyHTML.text(LazyHTML.from_fragment(html)) |> String.trim() == ""
  end

  test "tag badges render their label and use the requested color" do
    for {color, class} <- [
          blue: "bg-blue-100",
          black: "bg-gray-800",
          brown: "bg-amber-700",
          white: "bg-gray-50",
          yellow: "bg-yellow-100"
        ] do
      html =
        render_component(&CoreComponents.tag_badge/1, %{
          color: color,
          inner_block: [%{__slot__: :inner_block, inner_block: fn _, _ -> "follow-up" end}]
        })

      assert has_selector?(html, ".tag-badge.#{class}")
      assert LazyHTML.text(LazyHTML.from_fragment(html)) =~ "follow-up"
    end
  end

  test "a table without rows renders its column headers" do
    html =
      render_component(&CoreComponents.table/1, %{
        id: "empty-cases",
        rows: [],
        col: [%{label: "Case", inner_block: fn _, row -> row.name end, __slot__: :col}]
      })

    assert has_selector?(html, "table:has(#empty-cases) thead th")
    refute has_selector?(html, "#empty-cases tbody tr")
  end

  defp has_selector?(html, selector) do
    html |> LazyHTML.from_fragment() |> LazyHTML.query(selector) |> Enum.any?()
  end
end
