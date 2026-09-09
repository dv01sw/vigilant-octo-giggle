defmodule CaseManagerWeb.Components.FilterComponentTest do
  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest

  alias CaseManagerWeb.Components.FilterComponent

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
end
