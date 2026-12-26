defmodule CaseManagerWeb.Components.SelectComponentTest do
  use ExUnit.Case, async: true
  alias CaseManagerWeb.Components.SelectComponent
  alias Phoenix.LiveView.Socket

  describe "circular_index/3" do
    test "returns next index in circular manner" do
      assert SelectComponent.circular_index(0, 1, 3) == 1
      assert SelectComponent.circular_index(1, 1, 3) == 2
      assert SelectComponent.circular_index(2, 1, 3) == 0
    end

    test "returns previous index in circular manner" do
      assert SelectComponent.circular_index(0, -1, 3) == 2
      assert SelectComponent.circular_index(1, -1, 3) == 0
      assert SelectComponent.circular_index(2, -1, 3) == 1
    end

    test "handles empty list" do
      assert SelectComponent.circular_index(0, 1, 0) == 0
      assert SelectComponent.circular_index(0, -1, 0) == 0
    end

    test "handles single item list" do
      assert SelectComponent.circular_index(0, 1, 1) == 0
      assert SelectComponent.circular_index(0, -1, 1) == 0
    end

    test "handles negative current index" do
      assert SelectComponent.circular_index(-1, 1, 3) == 0
      assert SelectComponent.circular_index(0, -1, 1) == 0
      assert SelectComponent.circular_index(0, -1, 0) == 0
    end
  end

  test "a single select restores, changes and clears its selected item" do
    first = %{id: 1, name: "First"}
    second = %{id: 2, name: "Second"}
    form = Phoenix.Component.to_form(%{"actor" => "1"}, as: :case)

    assigns = %{
      id: "operator-select",
      form: form,
      field_name: :actor,
      search_function: fn _ -> [first, second] end,
      value_to_item_function: fn "1" -> first end,
      mode: :single
    }

    assert {:ok, socket} = SelectComponent.mount(%Socket{assigns: %{__changed__: %{}}})
    assert {:ok, socket} = SelectComponent.update(assigns, socket)
    assert socket.assigns.selected_item == first

    assert {:noreply, cleared} =
             SelectComponent.handle_event("remove_value", %{"index" => "0"}, socket)

    assert {:ok, cleared} = SelectComponent.update(assigns, cleared)
    assert cleared.assigns.selected_item == nil

    assert {:noreply, suggestions} =
             SelectComponent.handle_event(
               "autocomplete_key",
               %{"key" => "S", "value" => "Second"},
               cleared
             )

    assert {:noreply, selected} =
             SelectComponent.handle_event("select_value", %{"index" => "1"}, suggestions)

    assert {:ok, selected} = SelectComponent.update(assigns, selected)
    assert selected.assigns.selected_item == second

    assert {:noreply, ignored} =
             SelectComponent.handle_event(
               "autocomplete_key",
               %{"key" => "Enter", "value" => "Unknown"},
               selected
             )

    assert ignored.assigns.selected_item == second
  end

  test "an association selector can enter a new name when there are no search results" do
    form = Phoenix.Component.to_form(%{}, as: :case)
    socket = %Socket{assigns: %{__changed__: %{}}}

    assert {:ok, socket} = SelectComponent.mount(socket)

    assert {:ok, socket} =
             SelectComponent.update(
               %{
                 id: "actor-select",
                 form: form,
                 field_name: :actors,
                 search_function: fn _ -> [] end
               },
               socket
             )

    assert {:noreply, selected} =
             SelectComponent.handle_event(
               "autocomplete_key",
               %{"key" => "Enter", "value" => "New actor"},
               socket
             )

    assert selected.assigns.newly_selected == [%{name: "New actor"}]
  end
end
