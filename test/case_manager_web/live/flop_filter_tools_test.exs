defmodule CaseManagerWeb.FlopFilterToolsTest do
  use ExUnit.Case, async: true

  alias CaseManagerWeb.FlopFilterTools

  describe "date_to_datetime/1" do
    test "appends day bounds to occurred_at range filters" do
      params = %{
        "filters" => %{
          "0" => %{"field" => "occurred_at", "op" => ">=", "value" => "2024-03-10"},
          "1" => %{"field" => "occurred_at", "op" => "<=", "value" => "2024-03-12"},
          "2" => %{"field" => "status", "op" => "==", "value" => "open"},
          "3" => %{"field" => "occurred_at", "op" => "<=", "value" => ""}
        }
      }

      assert FlopFilterTools.date_to_datetime(params) == %{
               "filters" => %{
                 "0" => %{
                   "field" => "occurred_at",
                   "op" => ">=",
                   "value" => "2024-03-10T00:00:00"
                 },
                 "1" => %{
                   "field" => "occurred_at",
                   "op" => "<=",
                   "value" => "2024-03-12T23:59:59"
                 },
                 "2" => %{"field" => "status", "op" => "==", "value" => "open"},
                 "3" => %{"field" => "occurred_at", "op" => "<=", "value" => ""}
               }
             }
    end

    test "leaves existing timestamps unchanged" do
      params = %{
        "filters" => %{
          "0" => %{
            "field" => "occurred_at",
            "op" => ">=",
            "value" => "2024-03-10T00:00:00"
          }
        }
      }

      assert FlopFilterTools.date_to_datetime(params) == params
    end

    test "returns params unchanged when no filters are present" do
      params = %{"page" => "2"}

      assert FlopFilterTools.date_to_datetime(params) == params
    end
  end

  describe "datetime_to_date/1" do
    test "converts occurred_at DateTime values back to date strings" do
      filter = %Flop.Filter{field: :occurred_at, op: :>=, value: ~U[2024-03-10 00:00:00Z]}

      assert FlopFilterTools.datetime_to_date(filter) ==
               %Flop.Filter{field: :occurred_at, op: :>=, value: "2024-03-10"}
    end

    test "converts occurred_at ISO strings back to date strings" do
      filter = %Flop.Filter{field: :occurred_at, op: :<=, value: "2024-03-12T23:59:59"}

      assert FlopFilterTools.datetime_to_date(filter) ==
               %Flop.Filter{field: :occurred_at, op: :<=, value: "2024-03-12"}
    end

    test "leaves other filters unchanged" do
      filter = %Flop.Filter{field: :status, op: :==, value: "open"}

      assert FlopFilterTools.datetime_to_date(filter) == filter
    end
  end
end
