defmodule CaseManager.LatLonTimestampParserTest do
  use ExUnit.Case, async: true

  alias CaseManager.LatLonTimestampParser

  @time_zone_rome "Europe/Rome"
  @default_date %{day: 1, month: 9, year: 2024, time_zone: @time_zone_rome}

  test "missing timestamp components inherit the supplied date and zone" do
    assert %{hour: 23, minute: 5, year: 2024, month: 9, day: 1, time_zone: @time_zone_rome} =
             LatLonTimestampParser.fill_components_with_defaults(
               %{hour: 23, minute: 5},
               @default_date
             )
  end

  test "invalid calendar dates return an error" do
    components = %{year: 2024, month: 2, day: 30, hour: 12, minute: 0, time_zone: "Etc/UTC"}
    assert {:error, _reason} = LatLonTimestampParser.timestamp_components_to_datetime(components)
  end

  test "time zone conversion preserves parse errors and missing timestamps" do
    assert LatLonTimestampParser.maybe_shift_to_utc({:error, :invalid_date}, true) ==
             {:error, :invalid_date}

    assert LatLonTimestampParser.maybe_shift_to_utc(nil, true) == {:error, :no_datetime}
  end

  test "a timestamp with no parsed fields can fall back to the full supplied defaults" do
    defaults = Map.merge(@default_date, %{hour: 12, minute: 5})
    assert LatLonTimestampParser.fill_components_with_defaults(nil, defaults) == defaults
  end

  test "timestamp construction rejects incomplete components and unknown zones" do
    assert {:error, _} = LatLonTimestampParser.timestamp_components_to_datetime(%{year: 2024})

    invalid_zone = Map.merge(@default_date, %{hour: 12, minute: 5, time_zone: "Unknown/Zone"})
    assert {:error, _} = LatLonTimestampParser.timestamp_components_to_datetime(invalid_zone)
  end

  test "dotted coordinates are degrees and minutes when both fractions are below 60" do
    result = LatLonTimestampParser.parse("34.05N, 12.25E", @default_date)
    assert result.lat == %{deg: 34, min: 5}
    assert result.lon == %{deg: 12, min: 25}
  end

  test "dotted coordinates are both decimal degrees when one fraction is 60 or more" do
    result = LatLonTimestampParser.parse("34.80N, 12.25E", @default_date)
    assert result.lat == %{deg: 34, min: 48, sec: 0}
    assert result.lon == %{deg: 12, min: 15, sec: 0}

    result = LatLonTimestampParser.parse("N 34.05 E 10.70", @default_date)
    assert result.lat == %{deg: 34, min: 3, sec: 0}
    assert result.lon == %{deg: 10, min: 42, sec: 0}
  end

  test "a fraction of exactly 60 cannot be minutes" do
    result = LatLonTimestampParser.parse("N 34.60 E 10.25", @default_date)
    assert result.lat == %{deg: 34, min: 36, sec: 0}
    assert result.lon == %{deg: 10, min: 15, sec: 0}
  end

  test "retains fractional seconds from the four-part coordinate format" do
    result = LatLonTimestampParser.parse("N 31.30.45.22 E 12.30.45", @default_date)
    assert %{deg: 31, min: 30, sec: 45.22} = result.lat
    assert %{deg: 12, min: 30, sec: 45.0} = result.lon
  end

  test "a message without a reported time uses midnight on the default date" do
    assert %{lat: nil, lon: nil, timestamp: ~U[2024-09-01 00:00:00Z]} =
             LatLonTimestampParser.parse("Location pending", @default_date)
  end

  describe "parse/2" do
    test "parses simple format" do
      input = "N 34 26 857 E 11 55 126@ 18:44 08"
      result = LatLonTimestampParser.parse(input, @default_date, false)

      assert result.lat == %{deg: 34, min: 26, sec: 51}
      assert result.lon == %{deg: 11, min: 55, sec: 8}

      assert result.timestamp.hour == 18
      assert result.timestamp.minute == 44
      assert result.timestamp.day == 8
      assert result.timestamp.month == 9
      assert result.timestamp.year == 2024
      assert result.timestamp.time_zone == @time_zone_rome
    end

    test "parses format with CEST and date" do
      input = "N 3130867; E 01328543 @ 21:25 CEST 01/09"
      result = LatLonTimestampParser.parse(input, @default_date, false)

      assert result.lat == %{deg: 31, min: 30, sec: 52}
      assert result.lon == %{deg: 13, min: 28, sec: 33}

      assert result.timestamp.hour == 21
      assert result.timestamp.minute == 25
      assert result.timestamp.day == 1
      assert result.timestamp.month == 9
      assert result.timestamp.year == 2024
      assert result.timestamp.time_zone == "Europe/Rome"
    end

    test "parses decimal format with month name" do
      input = "34.20.300 10.13.750@04:08 CEST 01 SEP via CP"
      result = LatLonTimestampParser.parse(input, @default_date, false)

      assert result.lat == %{deg: 34, min: 20, sec: 18}
      assert result.lon == %{deg: 10, min: 13, sec: 45}

      assert result.timestamp.hour == 4
      assert result.timestamp.minute == 8
      assert result.timestamp.day == 1
      assert result.timestamp.month == 9
      assert result.timestamp.year == 2024
      assert result.timestamp.time_zone == "Europe/Rome"
    end

    test "shifts to UTC if shift_to_utc is true" do
      input = "N 34.45 E 10.25 @ 11.25 CEST 08 SEP"
      result = LatLonTimestampParser.parse(input, @default_date, true)

      assert result.lat == %{deg: 34, min: 45}
      assert result.lon == %{deg: 10, min: 25}

      # Shifted to UTC
      assert result.timestamp.hour == 9
      assert result.timestamp.minute == 25
      assert result.timestamp.day == 8
      assert result.timestamp.month == 9
      assert result.timestamp.year == 2024
      assert result.timestamp.time_zone == "Etc/UTC"
    end

    test "parses degrees minutes seconds format" do
      input = "33 03 55, 25 34 29 @21:20 CEST, 20 SEP"
      result = LatLonTimestampParser.parse(input, @default_date, false)

      assert result.lat == %{deg: 33, min: 3, sec: 55}
      assert result.lon == %{deg: 25, min: 34, sec: 29}

      assert result.timestamp.hour == 21
      assert result.timestamp.minute == 20
      assert result.timestamp.day == 20
      assert result.timestamp.month == 9
      assert result.timestamp.year == 2024
      assert result.timestamp.time_zone == "Europe/Rome"
    end

    test "parses complex DMS format with explicit year" do
      input = "N 034°052'012.966\" E 015°008'052.699 @ 2:51, 13 SEP 2024"
      result = LatLonTimestampParser.parse(input, @default_date, false)

      assert result.lat == %{deg: 34, min: 52, sec: 12.966}
      assert result.lon == %{deg: 15, min: 8, sec: 52.699}

      assert result.timestamp.hour == 2
      assert result.timestamp.minute == 51
      assert result.timestamp.day == 13
      assert result.timestamp.month == 9
      assert result.timestamp.year == 2024
      assert result.timestamp.time_zone == "Europe/Rome"
    end

    test "parses DMS format with short date" do
      input = "N 034 003'012.382\" E 023 010'033.943\" 06:38CEST 11.09.24"
      result = LatLonTimestampParser.parse(input, @default_date, false)

      assert result.lat == %{deg: 34, min: 3, sec: 12.382}
      assert result.lon == %{deg: 23, min: 10, sec: 33.943}

      assert result.timestamp.hour == 6
      assert result.timestamp.minute == 38
      assert result.timestamp.day == 11
      assert result.timestamp.month == 9
      assert result.timestamp.year == 2024
      assert result.timestamp.time_zone == "Europe/Rome"
    end

    test "parses decimal degrees with seconds" do
      input = "N 31.30.45.22 E 025.10.40 @ 21:24 CEST"
      result = LatLonTimestampParser.parse(input, @default_date, false)

      assert result.lat == %{deg: 31, min: 30, sec: 45.22}
      assert result.lon == %{deg: 25, min: 10, sec: 40}

      assert result.timestamp.hour == 21
      assert result.timestamp.minute == 24
      assert result.timestamp.day == 1
      assert result.timestamp.month == 9
      assert result.timestamp.year == 2024
      assert result.timestamp.time_zone == "Europe/Rome"
    end

    test "parses complex format" do
      input = "N 34 35 484, E 11 48 553 @ 10:20, 8 Sept"
      result = LatLonTimestampParser.parse(input, @default_date, false)

      assert result.lat == %{deg: 34, min: 35, sec: 29}
      assert result.lon == %{deg: 11, min: 48, sec: 33}

      assert result.timestamp.hour == 10
      assert result.timestamp.minute == 20
      assert result.timestamp.day == 8
      assert result.timestamp.month == 9
      assert result.timestamp.year == 2024
      assert result.timestamp.time_zone == "Europe/Rome"
    end

    test "parses degrees with altitude format" do
      input = "N 024 Deg 030'019.914\" Lon E 014 Deg 031'018.526\" Alt 00023m 17:12:06Z 05.09.24"
      result = LatLonTimestampParser.parse(input, @default_date, false)

      assert result.lat == %{deg: 24, min: 30, sec: 19.914}
      assert result.lon == %{deg: 14, min: 31, sec: 18.526}

      assert result.timestamp.hour == 17
      assert result.timestamp.minute == 12
      assert result.timestamp.day == 5
      assert result.timestamp.month == 9
      assert result.timestamp.year == 2024
      assert result.timestamp.time_zone == "UTC"
    end

    test "parses simple coordinate format" do
      input = "33 11 929 12 24 146 @ 07:15 CEST 10 SEP"
      result = LatLonTimestampParser.parse(input, @default_date, false)

      assert result.lat == %{deg: 33, min: 11, sec: 56}
      assert result.lon == %{deg: 12, min: 24, sec: 9}

      assert result.timestamp.hour == 7
      assert result.timestamp.minute == 15
      assert result.timestamp.day == 10
      assert result.timestamp.month == 9
      assert result.timestamp.year == 2024
      assert result.timestamp.time_zone == @time_zone_rome
    end

    test "parses degree decimal minutes format" do
      input = "34°44.928, 11°50.101 @ 07:15 CEST 10 SEP"
      result = LatLonTimestampParser.parse(input, @default_date, false)

      # 0.928 minutes = 55.68 seconds ≈ 56 seconds
      assert result.lat == %{deg: 34, min: 44, sec: 56}
      # 0.101 minutes = 6.06 seconds ≈ 56seconds
      assert result.lon == %{deg: 11, min: 50, sec: 6}

      assert result.timestamp.hour == 7
      assert result.timestamp.minute == 15
      assert result.timestamp.day == 10
      assert result.timestamp.month == 9
      assert result.timestamp.year == 2024
      assert result.timestamp.time_zone == @time_zone_rome
    end

    test "parses DMS with cardinal direction at end" do
      input = "38°21'18.8\"N 18°41'43.4\"E @ 07:15 CEST 10 SEP"
      result = LatLonTimestampParser.parse(input, @default_date, false)

      assert result.lat == %{deg: 38, min: 21, sec: 18.8}
      assert result.lon == %{deg: 18, min: 41, sec: 43.4}

      assert result.timestamp.hour == 7
      assert result.timestamp.minute == 15
      assert result.timestamp.day == 10
      assert result.timestamp.month == 9
      assert result.timestamp.year == 2024
      assert result.timestamp.time_zone == @time_zone_rome
    end

    test "parses degrees minutes with d/m markers" do
      input = "35d12mN 012d53mE @ 07:15 CEST 10 SEP"
      result = LatLonTimestampParser.parse(input, @default_date, false)
      assert result.lat == %{deg: 35, min: 12}
      assert result.lon == %{deg: 12, min: 53}

      assert result.timestamp.hour == 7
      assert result.timestamp.minute == 15
      assert result.timestamp.day == 10
      assert result.timestamp.month == 9
      assert result.timestamp.year == 2024
      assert result.timestamp.time_zone == @time_zone_rome
    end
  end

  describe "extract_lat/1" do
    # Add specific tests for extract_lat function
  end

  describe "extract_lon/1" do
    # Add specific tests for extract_lon function
  end

  describe "extract_timestamp/3" do
    # Add specific tests for extract_timestamp function
  end
end
