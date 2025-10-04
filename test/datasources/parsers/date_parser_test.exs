defmodule Datasources.Parsers.DateParserTest do
  use ExUnit.Case, async: true

  alias Datasources.Parsers.DateParser

  describe "parse_date/3" do
    test "parses DD.MM.YYYY with valid time" do
      {:ok, datetime} = DateParser.parse_date("23.09.2025", "14:30")
      assert datetime.year == 2025
      assert datetime.month == 9
      assert datetime.day == 23
      assert datetime.hour == 14
      assert datetime.minute == 30
      assert datetime.second == 0
      assert datetime.time_zone == "Etc/UTC"
    end

    test "parses DD/MM/YYYY with valid time" do
      {:ok, datetime} = DateParser.parse_date("23/09/2025", "14:30")
      assert datetime.year == 2025
      assert datetime.month == 9
      assert datetime.day == 23
    end

    test "parses DD.MM.YY with valid time" do
      {:ok, datetime} = DateParser.parse_date("23.09.25", "14:30")
      assert datetime.year == 2025
      assert datetime.month == 9
      assert datetime.day == 23
    end

    test "parses DD/MM/YY with valid time" do
      {:ok, datetime} = DateParser.parse_date("23/09/25", "14:30")
      assert datetime.year == 2025
      assert datetime.month == 9
      assert datetime.day == 23
    end

    test "parses with no time string" do
      {:ok, datetime} = DateParser.parse_date("23.09.2025")
      assert datetime.hour == 0
      assert datetime.minute == 0
    end

    test "parses with nil time string" do
      {:ok, datetime} = DateParser.parse_date("23.09.2025", nil)
      assert datetime.hour == 0
      assert datetime.minute == 0
    end

    test "parses with invalid time string" do
      {:ok, datetime} = DateParser.parse_date("23.09.2025", "invalid-time")
      assert datetime.hour == 0
      assert datetime.minute == 0
    end

    test "returns error for invalid date string" do
      assert DateParser.parse_date("2025-09-23") == {:error, :invalid_date_format}
      assert DateParser.parse_date("not a date") == {:error, :invalid_date_format}
      assert DateParser.parse_date(nil) == {:error, :invalid_date_string}
    end

    test "returns error for invalid date components" do
      assert DateParser.parse_date("32.09.2025") == {:error, :invalid_date}
      assert DateParser.parse_date("23.13.2025") == {:error, :invalid_date}
    end

    test "parses with a specific timezone" do
      {:ok, datetime} = DateParser.parse_date("23.09.2025", "14:30", tz: "America/New_York")
      assert datetime.time_zone == "America/New_York"
      assert datetime.utc_offset != 0
    end
  end

  describe "parse_date!/3" do
    test "parses a valid date and time string" do
      datetime = DateParser.parse_date!("23.09.2025", "14:30")
      assert datetime.year == 2025
      assert datetime.month == 9
      assert datetime.day == 23
      assert datetime.hour == 14
      assert datetime.minute == 30
    end

    test "raises on invalid date string" do
      assert_raise RuntimeError, "Invalid date/time: :invalid_date_format", fn ->
        DateParser.parse_date!("invalid-date")
      end
    end

    test "raises on nil date string" do
      assert_raise RuntimeError, "Invalid date/time: :invalid_date_string", fn ->
        DateParser.parse_date!(nil)
      end
    end

    test "raises on invalid date components" do
      assert_raise RuntimeError, "Invalid date/time: :invalid_date", fn ->
        DateParser.parse_date!("32.09.2025")
      end
    end
  end
end
