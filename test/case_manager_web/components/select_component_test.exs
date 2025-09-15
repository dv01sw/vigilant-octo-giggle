defmodule CaseManagerWeb.Components.SelectComponentTest do
  use ExUnit.Case, async: true
  alias CaseManagerWeb.Components.SelectComponent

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
end
