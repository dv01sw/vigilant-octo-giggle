defmodule CaseManagerWeb.Components.FilterComponentTest do
  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest

  alias CaseManagerWeb.Components.FilterComponent

  test "search uses the entered term and keeps the selected options" do
    options = [
      %{id: 1, value: "alpha", label: "Alpha", detail: "First"},
      %{id: 2, value: "bravo", label: "Bravo", detail: "Second"}
    ]

    assigns = %{
      id: "test-filter",
      form: %{id: "filter-form"},
      filter: %{},
      filter_index: 0,
      filter_field: :generic,
      label: "Generic filter",
      all_label: "All options",
      plural_label: "options",
      search_placeholder: "Search options",
      empty_message: "No matches",
      selection_values_fn: fn _filter -> ["bravo"] end,
      selected_items_fn: fn selected -> Enum.filter(options, &(&1.value in selected)) end,
      options_provider: fn term -> Enum.filter(options, &String.contains?(&1.value, term)) end,
      option_id_fn: & &1.id,
      option_value_fn: & &1.value,
      option_label_fn: & &1.label,
      option_detail_fn: & &1.detail,
      options_sort_fn: & &1.label
    }

    socket = %Phoenix.LiveView.Socket{assigns: %{__changed__: %{}}}
    assert {:ok, socket} = FilterComponent.mount(socket)
    assert {:ok, socket} = FilterComponent.update(assigns, socket)

    assert {:noreply, result} =
             FilterComponent.handle_event("search", %{"value" => "alpha"}, socket)

    assert %{search_term: "alpha", selected_values: ["bravo"]} = result.assigns

    assert {:noreply, cleared} = FilterComponent.handle_event("clear_all", %{}, result)
    assert cleared.assigns.selected_values == []
  end

  test "renders selected options and the configured filter fields" do
    options = [
      %{id: 1, value: "alpha", label: "Alpha", detail: "First"},
      %{id: 2, value: "bravo", label: "Bravo", detail: "Second"}
    ]

    html =
      render_component(FilterComponent, %{
        id: "generic-filter",
        form: %{id: "filter-form"},
        filter: %{},
        filter_index: 3,
        filter_field: :generic,
        label: "Generic filter",
        all_label: "All options",
        plural_label: "options",
        search_placeholder: "Search options...",
        empty_message: "No matching options.",
        selection_values_fn: fn _filter -> ["bravo"] end,
        selected_items_fn: fn selected_values ->
          Enum.filter(options, &(&1.value in selected_values))
        end,
        options_provider: fn _search_term -> options end,
        option_id_fn: & &1.id,
        option_value_fn: & &1.value,
        option_label_fn: & &1.label,
        option_detail_fn: & &1.detail,
        options_sort_fn: & &1.label
      })

    document = LazyHTML.from_fragment(html)

    assert LazyHTML.filter(document, "#generic-filter") != []

    assert LazyHTML.filter(
             document,
             "input[name='filters[3][field]'][value='generic']"
           ) != []

    assert LazyHTML.filter(
             document,
             "#generic-filter-option-2[value='bravo'][checked]"
           ) != []
  end

  test "summarizes zero, two and many selected values" do
    options = [
      %{id: 1, value: "alpha", label: "Alpha", detail: "First"},
      %{id: 2, value: "bravo", label: "Bravo", detail: "Second"},
      %{id: 3, value: "charlie", label: "Charlie", detail: "Third"}
    ]

    for {values, summary} <- [
          {[], "All options"},
          {["alpha", "bravo"], "Alpha, Bravo"},
          {["alpha", "bravo", "charlie"], "3 options selected"}
        ] do
      html =
        render_component(FilterComponent, %{
          id: "summary-filter",
          form: %{id: "filter-form"},
          filter: %{},
          filter_index: 0,
          filter_field: :generic,
          label: "Generic filter",
          all_label: "All options",
          plural_label: "options",
          search_placeholder: "Search options",
          empty_message: "No matches",
          selection_values_fn: fn _filter -> values end,
          selected_items_fn: fn selected -> Enum.filter(options, &(&1.value in selected)) end,
          options_provider: fn _term -> options end,
          option_id_fn: & &1.id,
          option_value_fn: & &1.value,
          option_label_fn: & &1.label,
          option_detail_fn: & &1.detail,
          options_sort_fn: & &1.label
        })

      document = LazyHTML.from_fragment(html)
      assert LazyHTML.text(LazyHTML.query(document, "#summary-filter summary")) =~ summary
    end
  end
end
