defmodule CaseManager.GeoToolsTest do
  use ExUnit.Case, async: true
  alias CaseManager.GeoTools

  test "bearing follows cardinal directions" do
    assert_in_delta GeoTools.calculate_bearing(0.0, 0.0, 10.0, 0.0), 0.0, 0.001
    assert_in_delta GeoTools.calculate_bearing(0.0, 0.0, 0.0, 10.0), 90.0, 0.001
    assert_in_delta GeoTools.calculate_bearing(0.0, 0.0, -10.0, 0.0), 180.0, 0.001
    assert_in_delta GeoTools.calculate_bearing(0.0, 0.0, 0.0, -10.0), 270.0, 0.001
  end

  test "converts DMS maps including values without seconds" do
    assert_in_delta GeoTools.dms_map_to_decimal(%{deg: 12, min: 30, sec: 18}), 12.505, 0.001
    assert_in_delta GeoTools.dms_map_to_decimal(%{deg: 12, min: 30}), 12.5, 0.001

    assert_in_delta GeoTools.dms_map_to_decimal(%{"deg" => 12, "min" => 30, "sec" => 18}),
                    12.505,
                    0.001

    assert_in_delta GeoTools.dms_map_to_decimal(%{"deg" => 12, "min" => 30}), 12.5, 0.001
  end

  test "a negative degree in a DMS map applies to the whole angle" do
    assert_in_delta GeoTools.dms_map_to_decimal(%{deg: -12, min: 30}), -12.5, 0.001
    assert_in_delta GeoTools.dms_map_to_decimal(%{"deg" => -12, "min" => 30}), -12.5, 0.001
  end

  test "uses longitude first when building a geographic point" do
    assert %Geo.Point{coordinates: {20.5, -12.5}} =
             GeoTools.geo_point_from_lat_lon(Decimal.new("-12.5"), Decimal.new("20.5"))
  end

  test "accepts degree-only, compact and decimal degree coordinates" do
    assert_in_delta GeoTools.short_string_to_float("34"), 34.0, 0.0001
    assert_in_delta GeoTools.short_string_to_float("34.5"), 34.5, 0.0001
    assert_in_delta GeoTools.short_string_to_float("345"), 3.75, 0.0001
    assert_in_delta GeoTools.short_string_to_float("034030"), 34.5, 0.0001
    assert_raise ArgumentError, fn -> GeoTools.short_string_to_float("0341230") end
  end

  test "absent case positions serialize as empty map inputs" do
    assert GeoTools.positions_for_livemap(nil) == []
    assert GeoTools.position_types_for_livemap(nil) == %{}
  end

  describe "dms_to_point/1" do
    test "converts valid DMS string to Geo.Point" do
      assert GeoTools.dms_to_point("34° 14' 00 N, 12° 58' 00 E") == %Geo.Point{
               coordinates: {12.966666666666667, 34.233333333333334},
               properties: %{}
             }
    end

    test "handles negative coordinates" do
      assert GeoTools.dms_to_point("34° 14' 00 S, 12° 58' 00 W") == %Geo.Point{
               coordinates: {-12.966666666666667, -34.233333333333334},
               properties: %{}
             }
    end

    test "raises error for invalid DMS string" do
      assert_raise MatchError, fn ->
        GeoTools.dms_to_point("Invalid DMS string")
      end
    end

    test "handles unexpected whitespaces in the input string" do
      assert GeoTools.dms_to_point("  34°   14'   00   N  ,  12°   58'   00   E  ") == %Geo.Point{
               coordinates: {12.966666666666667, 34.233333333333334},
               properties: %{}
             }
    end

    test "handles missing seconds in the DMS string" do
      assert GeoTools.dms_to_point("34° 14' N, 12° 58' E") == %Geo.Point{
               coordinates: {12.966666666666667, 34.233333333333334},
               properties: %{}
             }
    end
  end

  describe "point_to_dms_string/1" do
    test "converts Geo.Point to DMS string" do
      point = %Geo.Point{coordinates: {12.966666666666667, 34.233333333333334}, properties: %{}}
      assert GeoTools.point_to_dms_string(point) == "34° 14' 00\" N, 12° 58' 00\" E"
    end

    test "handles negative coordinates" do
      point = %Geo.Point{coordinates: {-12.966666666666667, -34.233333333333334}, properties: %{}}
      assert GeoTools.point_to_dms_string(point) == "34° 14' 00\" S, 12° 58' 00\" W"
    end

    test "handles rounding of near-integer degrees" do
      point = %Geo.Point{coordinates: {12.9999999999999, 34.9999999999999}, properties: %{}}
      assert GeoTools.point_to_dms_string(point) == "35° 00' 00\" N, 13° 00' 00\" E"
    end

    test "converts Geo.Point to DMS string without seconds" do
      point = %Geo.Point{coordinates: {12.966666666666667, 34.233333333333334}, properties: %{}}
      assert GeoTools.point_to_dms_string(point, seconds: false) == "34° 14' N, 12° 58' E"
    end

    test "converts Geo.Point to DMS string without seconds and rounds up" do
      point = %Geo.Point{coordinates: {12.975, 34.23888888888889}, properties: %{}}
      assert GeoTools.point_to_dms_string(point, seconds: false) == "34° 14' N, 12° 59' E"
    end

    test "converts Geo.Point to DMS string without seconds and rounds up to next degree" do
      point = %Geo.Point{coordinates: {12.999, 34.999}, properties: %{}}
      assert GeoTools.point_to_dms_string(point, seconds: false) == "35° 00' N, 13° 00' E"
    end
  end

  describe "number_to_dms_string/2" do
    test "converts positive decimal to DMS string" do
      assert GeoTools.number_to_dms_string(34.233333333333334, :lat) == "34° 14' 00\" N"
    end

    test "converts negative decimal to DMS string" do
      assert GeoTools.number_to_dms_string(-12.966666666666667, :lon) == "12° 58' 00\" W"
    end

    test "handles Decimal input" do
      assert GeoTools.number_to_dms_string(Decimal.new("34.233333333333334"), :lat) ==
               "34° 14' 00\" N"

      assert GeoTools.number_to_dms_string(Decimal.new("-12.966666666666667"), :lon) ==
               "12° 58' 00\" W"
    end
  end

  describe "number_to_short_string/2" do
    test "converts positive decimal to short string" do
      assert GeoTools.number_to_short_string(34.233333333333334) == "34 14 00"
    end

    test "rounds seconds correctly" do
      assert GeoTools.number_to_short_string(12.7333333333333) == "12 44 00"
    end

    test "converts negative decimal to short string" do
      assert GeoTools.number_to_short_string(-12.966666666666667) == "-12 58 00"
    end

    test "converts tuple of decimals to short string" do
      assert GeoTools.number_to_short_string({34.233333333333334, 12.966666666666667}) ==
               "34 14 00 / 12 58 00"
    end

    test "handles negative coordinates in tuple" do
      assert GeoTools.number_to_short_string({-34.233333333333334, -12.966666666666667}) ==
               "-34 14 00 / -12 58 00"
    end

    test "handles tuple of Decimal.new numbers" do
      assert GeoTools.number_to_short_string(
               {Decimal.new("34.233333333333334"), Decimal.new("12.966666666666667")}
             ) == "34 14 00 / 12 58 00"
    end

    test "converts to compact format when compact: true" do
      assert GeoTools.number_to_short_string({34.233333333333334, 12.966666666666667}, true) ==
               "3414/01258"
    end
  end

  describe "point_to_short_string/1" do
    test "converts Geo.Point to short string" do
      point = %Geo.Point{coordinates: {12.43725628, 34.233333333333334}, properties: %{}}
      assert GeoTools.point_to_short_string(point) == "34 14 00 / 12 26 14"
    end
  end

  describe "short_string_to_float/1" do
    test "converts short string to decimal" do
      assert GeoTools.short_string_to_float("34 14") == 34.233333333333334
    end

    test "converts 4-digit/5-digit format" do
      assert GeoTools.short_string_to_float("01234") == 12.566666666666666
      assert GeoTools.short_string_to_float("3512") == 35.2
    end

    test "handles leading zeros" do
      assert GeoTools.short_string_to_float("05 08") == 5.133333333333334
    end

    test "handles unexpected whitespaces" do
      assert GeoTools.short_string_to_float("  34  14  ") == 34.233333333333334
      assert GeoTools.short_string_to_float(" 05   08 ") == 5.133333333333334
    end

    test "handles negative degrees" do
      assert GeoTools.short_string_to_float("-34 14") == -34.233333333333334
    end

    test "refuses negative minutes" do
      assert_raise ArgumentError, fn ->
        GeoTools.short_string_to_float("34 -14")
      end
    end

    test "refuses minutes larger 60" do
      assert_raise ArgumentError, fn ->
        GeoTools.short_string_to_float("34 61")
      end
    end

    test "converts short string with seconds to decimal" do
      assert GeoTools.short_string_to_float("34 14 20") == 34.23888888888889
    end

    test "handles leading zeros in seconds" do
      assert GeoTools.short_string_to_float("05 08 05") == 5.134722222222223
    end

    test "handles unexpected whitespaces with seconds" do
      assert GeoTools.short_string_to_float("  34  14  20  ") == 34.23888888888889
    end

    test "handles negative degrees with seconds" do
      assert GeoTools.short_string_to_float("-34 14 20") == -34.23888888888889
    end

    test "refuses negative seconds" do
      assert_raise ArgumentError, fn ->
        GeoTools.short_string_to_float("34 14 -20")
      end
    end

    test "refuses seconds larger than 60" do
      assert_raise ArgumentError, fn ->
        GeoTools.short_string_to_float("34 14 61")
      end
    end

    test "handles short string with hour and decimal minutes" do
      assert GeoTools.short_string_to_float("34 32.11") == 34.53516666666667
    end
  end

  describe "combined_short_string_to_float/1" do
    test "converts combined short string to decimal tuple" do
      assert GeoTools.combined_short_string_to_float("34 14 / 12 58") ==
               {34.233333333333334, 12.966666666666667}
    end

    test "converts 4-digit/5-digit format in combined string" do
      assert GeoTools.combined_short_string_to_float("1234/01234") ==
               {12.566666666666666, 12.566666666666666}
    end

    test "handles unexpected whitespaces" do
      assert GeoTools.combined_short_string_to_float("  34  14  /   12  58  ") ==
               {34.233333333333334, 12.966666666666667}
    end

    test "handles floating point minute" do
      assert GeoTools.combined_short_string_to_float("34 14.5 / 12 58.25") ==
               {34.24166666666667, 12.970833333333333}
    end

    test "converts combined short string with seconds to decimal tuple" do
      assert GeoTools.combined_short_string_to_float("34 14 20 / 12 58 30") ==
               {34.23888888888889, 12.975}
    end

    test "handles unexpected whitespaces with seconds" do
      assert GeoTools.combined_short_string_to_float("  34  14  20  /   12  58  30  ") ==
               {34.23888888888889, 12.975}
    end

    test "handles leading zeros in seconds" do
      assert GeoTools.combined_short_string_to_float("05 08 05 / 01 02 03") ==
               {5.134722222222223, 1.0341666666666667}
    end

    test "handles negative degrees with seconds" do
      assert GeoTools.combined_short_string_to_float("-34 14 20 / -12 58 30") ==
               {-34.23888888888889, -12.975}
    end

    test "refuses negative seconds" do
      assert_raise ArgumentError, fn ->
        GeoTools.combined_short_string_to_float("34 14 -20 / 12 58 30")
      end
    end

    test "refuses degrees > 180" do
      assert_raise ArgumentError, fn ->
        GeoTools.combined_short_string_to_float("181 00 00 / 0 00 00")
      end

      assert_raise ArgumentError, fn ->
        GeoTools.combined_short_string_to_float("0 00 00 / 190 00 00")
      end
    end

    test "handles short code with decimal degrees" do
      assert GeoTools.combined_short_string_to_float("23.33 / 11.57") ==
               {23.33, 11.57}
    end

    test "handles strings with degree symbols and ticks" do
      assert GeoTools.combined_short_string_to_float("34° 14' 20\" / 12° 58' 30\"") ==
               {34.23888888888889, 12.975}
    end

    test "handles strings with degree symbols, ticks, and whitespace variations" do
      assert GeoTools.combined_short_string_to_float("  34°  14'  20\"  /   12°  58'  30\"  ") ==
               {34.23888888888889, 12.975}
    end

    test "handles strings with degree symbols and ticks for decimal minutes" do
      assert GeoTools.combined_short_string_to_float("34° 14.5' / 12° 58.25'") ==
               {34.24166666666667, 12.970833333333333}
    end

    test "handles strings with degree symbols and N/E direction indicators" do
      assert GeoTools.combined_short_string_to_float("34° 14.5' N / 12° 58.25' E") ==
               {34.24166666666667, 12.970833333333333}
    end
  end

  describe "distance_in_km/4" do
    test "calculates distance between two points" do
      # Coordinates for New York and London
      ny_lat = 40.7128
      ny_lon = -74.0060
      london_lat = 51.5074
      london_lon = -0.1278

      # Expected distance is approximately 5570 km
      distance = GeoTools.distance_in_km(ny_lat, ny_lon, london_lat, london_lon)
      assert_in_delta distance, 5570, 10
    end

    test "returns 0 for same coordinates" do
      lat = 34.0522
      lon = -118.2437
      assert GeoTools.distance_in_km(lat, lon, lat, lon) == 0
    end

    test "handles negative coordinates correctly" do
      # Sydney to Buenos Aires
      sydney_lat = -33.8688
      sydney_lon = 151.2093
      buenos_aires_lat = -34.6037
      buenos_aires_lon = -58.3816

      # Expected distance is approximately 11802 km
      distance =
        GeoTools.distance_in_km(sydney_lat, sydney_lon, buenos_aires_lat, buenos_aires_lon)

      assert_in_delta distance, 11_802, 100
    end

    test "calculates short distances accurately" do
      # Two points in Los Angeles
      point1_lat = 34.0522
      point1_lon = -118.2437
      point2_lat = 34.0532
      point2_lon = -118.2447

      # Expected distance is approximately 0.14 km
      distance = GeoTools.distance_in_km(point1_lat, point1_lon, point2_lat, point2_lon)
      assert_in_delta distance, 0.14, 0.01
    end
  end

  describe "stability of short string conversion" do
    test "short string to decimal and back becomes stable after first round" do
      initial_short_string = "34 14 00"
      decimal = GeoTools.short_string_to_float(initial_short_string)
      first_round_short_string = GeoTools.number_to_short_string(decimal)
      assert first_round_short_string == initial_short_string

      second_round_decimal = GeoTools.short_string_to_float(first_round_short_string)
      second_round_short_string = GeoTools.number_to_short_string(second_round_decimal)
      assert second_round_short_string == first_round_short_string

      third_round_decimal = GeoTools.short_string_to_float(second_round_short_string)
      third_round_short_string = GeoTools.number_to_short_string(third_round_decimal)
      assert third_round_short_string == second_round_short_string
    end

    test "stability with negative values" do
      initial_short_string = "-12 58 00"
      decimal = GeoTools.short_string_to_float(initial_short_string)
      first_round_short_string = GeoTools.number_to_short_string(decimal)
      assert first_round_short_string == initial_short_string

      second_round_decimal = GeoTools.short_string_to_float(first_round_short_string)
      second_round_short_string = GeoTools.number_to_short_string(second_round_decimal)
      assert second_round_short_string == first_round_short_string
    end
  end

  describe "short_string_to_point/1" do
    test "converts short string to Geo.Point" do
      assert GeoTools.short_string_to_point("34 14 / 12 58") == %Geo.Point{
               coordinates: {12.966666666666667, 34.233333333333334},
               properties: %{}
             }
    end
  end

  describe "average_distance_over_time" do
    test "average_distance_over_time with aligned tracks" do
      positions1 = [
        [1_735_689_660, 10.1, 10.1],
        [1_735_689_600, 10.0, 10.0]
      ]

      positions2 = [
        [1_735_689_660, 10.1, 10.1],
        [1_735_689_600, 10.0, 10.0]
      ]

      # distance should be 0
      assert GeoTools.average_distance_over_time(positions1, positions2) == 0.0

      positions3 = [
        [1_735_689_720, 34.502, 15.502],
        [1_735_689_660, 34.501, 15.501],
        [1_735_689_600, 34.5, 15.5]
      ]

      positions4 = [
        [1_735_689_720, 34.5021, 15.5021],
        [1_735_689_660, 34.5011, 15.5011],
        [1_735_689_600, 34.5001, 15.5001]
      ]

      distance = GeoTools.average_distance_over_time(positions3, positions4)
      assert_in_delta distance, 0.014, 0.001
    end

    test "average_distance_over_time with gaps" do
      # pos2 has a gap
      positions1 = [
        [1_735_689_720, 10.2, 10.2],
        [1_735_689_660, 10.1, 10.1],
        [1_735_689_600, 10.0, 10.0]
      ]

      positions2 = [
        [1_735_689_720, 10.2, 10.2],
        # no 00:01:00 point
        [1_735_689_600, 10.0, 10.0]
      ]

      # shorter is pos2.
      # for pos2[0], closest in pos1 is pos1[0] (dist 0)
      # for pos2[1], closest in pos1 is pos1[2] (dist 0)
      # avg is 0
      assert GeoTools.average_distance_over_time(positions1, positions2) == 0.0
    end

    test "average_distance_over_time with irregular, overlapping tracks" do
      # Track 1: longer, regular intervals
      positions1 = [
        [1_735_689_900, 10.5, 10.5],
        [1_735_689_840, 10.4, 10.4],
        [1_735_689_780, 10.3, 10.3],
        [1_735_689_720, 10.2, 10.2],
        [1_735_689_660, 10.1, 10.1],
        [1_735_689_600, 10.0, 10.0]
      ]

      # Track 2: shorter, irregular intervals, joins later
      positions2 = [
        [1_735_689_900, 10.51, 10.51],
        [1_735_689_780, 10.31, 10.31],
        [1_735_689_720, 10.21, 10.21]
      ]

      distance = GeoTools.average_distance_over_time(positions1, positions2)
      assert_in_delta distance, 1.55, 0.01
    end
  end
end
