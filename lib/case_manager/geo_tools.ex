defmodule CaseManager.GeoTools do
  @doc """
  Parses a degree/minute/second coordinate string into a Geo.Point.

  ## Examples

  iex> CaseManager.Geo.dms_to_point("34° 14‘ 00 N, 12° 58’ 00 E")
    %Geo.Point{coordinates: {12.94722222222222, 34.27777777777778}, properties: %{}}
  """

  def dms_to_point(dms_str) do
    [lat, lon] = String.split(dms_str, ",")
    {lat_deg, lat_min, lat_sec, lat_dir} = parse_dms(String.trim(lat))
    {lon_deg, lon_min, lon_sec, lon_dir} = parse_dms(String.trim(lon))

    lat_decimal = dms_to_float(lat_deg, lat_min, lat_sec, lat_dir)
    lon_decimal = dms_to_float(lon_deg, lon_min, lon_sec, lon_dir)

    %Geo.Point{coordinates: {lon_decimal, lat_decimal}, properties: %{}}
  end

  @doc """
  Converts a Geo.Point to a degree/minute/second coordinate string.
  An option `seconds: false` can be passed to round to the nearest minute.

  ## Examples

  iex> point = %Geo.Point{coordinates: {12.966666666666667, 34.233333333333334}, properties: %{}}
  iex> CaseManager.GeoTools.point_to_dms_string(point)
  "34° 14' 00\" N, 12° 58' 00\" E"

  iex> point = %Geo.Point{coordinates: {12.966666666666667, 34.233333333333334}, properties: %{}}
  iex> CaseManager.GeoTools.point_to_dms_string(point, seconds: false)
  "34° 14' N, 12° 58' E"
  """
  def point_to_dms_string(%Geo.Point{coordinates: {lon, lat}}, opts \\ []) do
    show_seconds = Keyword.get(opts, :seconds, true)
    lat_dms = number_to_dms_string(lat, :lat, seconds: show_seconds)
    lon_dms = number_to_dms_string(lon, :lon, seconds: show_seconds)
    "#{lat_dms}, #{lon_dms}"
  end

  @doc """
  Converts a decimal coordinate to a degree/minute/second string.
  An option `seconds: false` can be passed to round to the nearest minute.

  ## Examples

  iex> CaseManager.GeoTools.number_to_dms_string(34.233333333333334, :lat)
  "34° 14' 00\" N"

  iex> CaseManager.GeoTools.number_to_dms_string(-12.966666666666667, :lon)
  "12° 58' 00\" W"

  iex> CaseManager.GeoTools.number_to_dms_string(-12.975, :lon, seconds: false)
  "12° 59' W"
  """
  def number_to_dms_string(decimal, directions, opts \\ []) do
    show_seconds = Keyword.get(opts, :seconds, true)
    {deg, min, sec, dir} = number_to_dms_with_direction(decimal, directions)

    if show_seconds do
      "#{pad_int(deg, 2)}° #{pad_int(min, 2)}' #{pad_int(sec, 2)}\" #{dir}"
    else
      {deg, min} = round_dms_to_minutes(deg, min, sec)
      "#{pad_int(deg, 2)}° #{pad_int(min, 2)}' #{dir}"
    end
  end

  @doc """
  Converts a tuple of decimal coordinates {lat, lon} to a short string format (DEG MIN / DEG MIN).

  ## Examples

  iex> CaseManager.Geo.number_to_short_string({34.27777777777778, 12.94722222222222})
  "34 17 / 12 57"

  iex> CaseManager.Geo.number_to_short_string(34.27777777777778)
  "34 17"

  iex> CaseManager.Geo.number_to_short_string(-12.94722222222222)
  "12 57"
  """
  def number_to_short_string(decimal, compact \\ false, five \\ false)

  def number_to_short_string({lat, lon}, compact, _five) do
    lat_short = number_to_short_string(lat, compact)
    lon_short = number_to_short_string(lon, compact, true)
    separator = if compact, do: "/", else: " / "
    "#{lat_short}#{separator}#{lon_short}"
  end

  def number_to_short_string(decimal, compact, five) do
    {deg, min, sec} = number_to_dms(decimal)
    rounded_sec = round(sec)

    deg_str =
      if compact && five do
        pad_int(deg, 3)
      else
        Integer.to_string(deg)
      end

    if compact do
      "#{deg_str}#{pad_int(min, 2)}"
    else
      "#{deg_str} #{pad_int(min, 2)} #{pad_int(rounded_sec, 2)}"
    end
  end

  @doc """
  Converts a Geo.Point to a short string format (DEG MIN / DEG MIN).

  ## Examples

  iex> point = %Geo.Point{coordinates: {12.94722222222222, 34.27777777777778}, properties: %{}}
  iex> CaseManager.Geo.point_to_short_string(point)
  "34 17 / 12 57"
  """
  def point_to_short_string(%Geo.Point{coordinates: {lon, lat}}) do
    lat_short = number_to_short_string(lat)
    lon_short = number_to_short_string(lon)
    "#{lat_short} / #{lon_short}"
  end

  @doc """
  Converts a short string format (DEG MIN) to a decimal coordinate.
  The minute part can be either an integer or a float.

  ## Examples

  iex> CaseManager.Geo.short_string_to_float("34 17")
  34.28333333333333

  iex> CaseManager.Geo.short_string_to_float("12 57")
  12.95

  iex> CaseManager.Geo.short_string_to_float("34 17.5")
  34.29166666666667
  """
  def short_string_to_float(short_string) do
    [deg, min, sec] =
      short_string
      |> String.trim()
      |> String.replace(~r/[ESWN]/, "")
      |> String.split()
      |> parse_short_string_components()

    # Don't accept negative minutes
    if min < 0 || sec < 0 do
      raise ArgumentError, message: "Minutes and Seconds must be positive"
    end

    # Don't accept degrees larger than 180
    if abs(deg) > 180 do
      raise ArgumentError, message: "Degrees must be between -180 and 180"
    end

    # Don't accept minutes greater than 60
    if min > 60 || sec > 60 do
      raise ArgumentError, message: "Minutes and Seconds must be less than 60"
    end

    # Depending on the negative sign of the degree, the minutes and seconds need to be added or subtracted
    if deg >= 0 do
      deg + min / 60 + sec / 3600
    else
      deg - min / 60 - sec / 3600
    end
  end

  # if three take first letter as deg, others as minute.
  # if four degdeg minmin
  # if five degdegdeg minmin
  defp parse_short_string_components([deg]) do
    if String.contains?(deg, ".") do
      parse_short_string_components([deg, "0", "0"])
    else
      case String.length(deg) do
        2 ->
          parse_short_string_components([deg, "0", "0"])

        3 ->
          {deg_part, min_part} = String.split_at(deg, 1)
          parse_short_string_components([deg_part, min_part, "0"])

        4 ->
          {deg_part, min_part} = String.split_at(deg, 2)
          parse_short_string_components([deg_part, min_part, "0"])

        5 ->
          {deg_part, min_part} = String.split_at(deg, 3)
          parse_short_string_components([deg_part, min_part, "0"])

        6 ->
          {deg_part, min_part} = String.split_at(deg, 3)
          parse_short_string_components([deg_part, min_part, "0"])

        _ ->
          parse_short_string_components([deg, "0", "0"])
      end
    end
  end

  defp parse_short_string_components([deg, min]) do
    parse_short_string_components([deg, min, "0"])
  end

  defp parse_short_string_components([deg, min, sec]) do
    {deg, _} = Float.parse(deg)
    {min, _} = Float.parse(min)
    {sec, _} = Float.parse(sec)
    [deg, min, sec]
  end

  def dms_map_to_decimal(%{deg: deg, min: min, sec: sec}) do
    dms_to_float(deg, min, sec)
  end

  def dms_map_to_decimal(%{"deg" => deg, "min" => min, "sec" => sec}) do
    dms_to_float(deg, min, sec)
  end

  def dms_map_to_decimal(%{deg: deg, min: min}) do
    dms_to_float(deg, min, 0)
  end

  def dms_map_to_decimal(%{"deg" => deg, "min" => min}) do
    dms_to_float(deg, min, 0)
  end

  @doc """
  Converts a combined short string format (DEG MIN / DEG MIN) to a tuple of decimal coordinates.

  ## Examples

  iex> CaseManager.Geo.combined_short_string_to_float("34 17 / 12 57")
  {34.28333333333333, 12.95}
  """
  def combined_short_string_to_float(combined_short_string) do
    [lat_string, lon_string] = String.split(combined_short_string, ~r{[/,]})
    lat = lat_string |> short_string_to_float()
    lon = lon_string |> short_string_to_float()
    {lat, lon}
  end

  @doc """
  Converts a short string format (DEG MIN / DEG MIN) to a Geo.Point.

  ## Examples

  iex> CaseManager.Geo.short_string_to_point("34 17 / 12 57")
  %Geo.Point{coordinates: {12.95, 34.28333333333333}, properties: %{}}
  """
  def short_string_to_point(short_string) do
    [lat_string, lon_string] = String.split(short_string, " / ")
    lat = short_string_to_float(lat_string)
    lon = short_string_to_float(lon_string)
    %Geo.Point{coordinates: {lon, lat}, properties: %{}}
  end

  @doc """
  Creates a Geo.Point struct from latitude and longitude coordinates.

  ## Parameters
    - lat: Latitude as float or Decimal
    - lon: Longitude as float or Decimal

  ## Examples

      iex> CaseManager.Geo.geo_point_from_lat_lon(34.28333, 12.95)
      %Geo.Point{coordinates: {12.95, 34.28333}, srid: 4326}
  """
  def geo_point_from_lat_lon(lat, lon) when is_float(lat) and is_float(lon) do
    %Geo.Point{
      coordinates: {lon, lat},
      srid: 4326
    }
  end

  def geo_point_from_lat_lon(lat, lon) do
    %Geo.Point{
      coordinates: {Decimal.to_float(lon), Decimal.to_float(lat)},
      srid: 4326
    }
  end

  @doc """
  Take a case and returns a map containing basic case info and a list of positions
  for use in the livemap.

  ## Returns
    List of a map %{
      positions: [],
      id: id,
      type: :case,
      name: name
    }
  """
  def prepare_case_for_livemap(case) do
    %{
      positions: positions_for_livemap(case.positions),
      position_types: position_types_for_livemap(case.positions),
      id: case.id,
      type: :case,
      name: case.name
    }
  end

  @doc """
  Reduces a list of %Position{} to the basic info needed for the livemap.

  ## Returns
    List of a list of [[timestamp, lat, lon], [timestamp, lat, lon], ...]
  """
  def positions_for_livemap(positions) when is_list(positions) do
    positions
    |> Enum.filter(&valid_position_for_livemap?/1)
    |> Enum.sort_by(& &1.timestamp, DateTime)
    |> Enum.map(fn pos ->
      {lon, lat} = pos.pos_geo.coordinates

      [pos.timestamp |> DateTime.to_unix(), lat, lon]
    end)
  end

  def positions_for_livemap(_positions), do: []

  def position_types_for_livemap(positions) when is_list(positions) do
    positions
    |> Enum.filter(&valid_position_for_livemap?/1)
    |> Map.new(fn position ->
      {DateTime.to_unix(position.timestamp), position.type}
    end)
  end

  def position_types_for_livemap(_positions), do: %{}

  defp valid_position_for_livemap?(%{
         pos_geo: %Geo.Point{coordinates: {_lon, _lat}},
         timestamp: %DateTime{}
       }) do
    true
  end

  defp valid_position_for_livemap?(_position), do: false

  defp number_to_dms(%Decimal{} = decimal) do
    ## Convert to float and continue normally
    float = Decimal.to_float(decimal)
    number_to_dms(float)
  end

  defp number_to_dms(float) when is_float(float) do
    abs_float = abs(float)
    deg = trunc(float)
    abs_deg = abs(deg)
    min = trunc((abs_float - abs_deg) * 60)
    sec = round(((abs_float - abs_deg) * 60 - min) * 60)

    # Is this the most elegant solution?
    if sec == 60 do
      {deg, min + 1, 0}
    else
      {deg, min, sec}
    end
  end

  defp number_to_dms_with_direction(%Decimal{} = decimal, direction) do
    ## Convert to float and continue normally
    float = Decimal.to_float(decimal)

    number_to_dms_with_direction(float, direction)
  end

  defp number_to_dms_with_direction(float, direction) when is_float(float) do
    abs_float = abs(float)
    total_seconds = round(abs_float * 3600)

    sec = rem(total_seconds, 60)
    total_minutes = div(total_seconds, 60)
    min = rem(total_minutes, 60)
    deg = div(total_minutes, 60)

    dir = get_dms_direction(direction, float >= 0)

    {deg, min, sec, dir}
  end

  defp round_dms_to_minutes(deg, 59, sec) when sec >= 30, do: {deg + 1, 0}
  defp round_dms_to_minutes(deg, min, sec) when sec >= 30, do: {deg, min + 1}
  defp round_dms_to_minutes(deg, min, _sec), do: {deg, min}

  defp pad_int(int, count), do: Integer.to_string(int) |> String.pad_leading(count, "0")

  defp parse_dms(dms) do
    case Regex.run(~r/(\d+)°\s*(\d+)['\‘]\s*(\d*)?\s*([NSEW])/, dms, capture: :all_but_first) do
      [deg, min, sec, dir] ->
        {String.to_integer(deg), String.to_integer(min), parse_seconds(sec), dir}
    end
  end

  defp get_dms_direction(key, positive) do
    cond do
      key == :lat && positive -> "N"
      key == :lat && !positive -> "S"
      key == :lon && positive -> "E"
      key == :lon && !positive -> "W"
    end
  end

  ## Handle missing seconds
  defp parse_seconds(""), do: 0
  defp parse_seconds(sec), do: String.to_integer(sec)

  defp dms_to_float(deg, min, sec, dir \\ nil) do
    magnitude = abs(deg) + min / 60 + sec / 3600
    decimal = if deg < 0, do: -magnitude, else: magnitude

    case dir do
      dir when dir in ["S", "W"] -> -decimal
      _ -> decimal
    end
  end

  # Haversine formula to calculate distance between two points
  def distance_in_km(lat1, lon1, lat2, lon2) do
    # Earth radius in km
    r = 6371

    dlat_rad = degrees_to_radians(lat2 - lat1)
    dlon_rad = degrees_to_radians(lon2 - lon1)

    a =
      :math.sin(dlat_rad / 2) * :math.sin(dlat_rad / 2) +
        :math.cos(degrees_to_radians(lat1)) * :math.cos(degrees_to_radians(lat2)) *
          :math.sin(dlon_rad / 2) * :math.sin(dlon_rad / 2)

    c = 2 * :math.atan2(:math.sqrt(a), :math.sqrt(1 - a))
    r * c
  end

  def calculate_bearing(lat1, lon1, lat2, lon2) do
    lat1_rad = degrees_to_radians(lat1)
    lat2_rad = degrees_to_radians(lat2)
    dlon_rad = degrees_to_radians(lon2 - lon1)

    y = :math.sin(dlon_rad) * :math.cos(lat2_rad)

    x =
      :math.cos(lat1_rad) * :math.sin(lat2_rad) -
        :math.sin(lat1_rad) * :math.cos(lat2_rad) * :math.cos(dlon_rad)

    bearing_rad = :math.atan2(y, x)
    bearing_deg = radians_to_degrees(bearing_rad)

    # Normalize to 0-360
    if bearing_deg < 0, do: bearing_deg + 360, else: bearing_deg
  end

  def average_distance_over_time(positions1, positions2) do
    # Find overlapping period
    start_time =
      min(positions1 |> List.last() |> hd(), positions2 |> List.last() |> hd())

    stop_time = max(positions1 |> hd() |> hd(), positions2 |> hd() |> hd())

    # Cut tracks to overlapping time
    positions1 = take_period(positions1, start_time, stop_time)
    positions2 = take_period(positions2, start_time, stop_time)

    if Enum.empty?(positions1) || Enum.empty?(positions2) do
      # After cutting, one might be empty if there's no overlap
      1.0e10
    else
      {shorter, longer} =
        if length(positions1) < length(positions2) do
          {positions1, positions2}
        else
          {positions2, positions1}
        end

      distances =
        Enum.map(shorter, fn pos ->
          closest_pos = find_closest_position(pos, longer)
          get_distance_of_pair({pos, closest_pos})
        end)

      Enum.sum(distances) / length(distances)
    end
  end

  def find_closest_position([ts1 | _], positions2) do
    Enum.min_by(positions2, fn [ts2 | _] -> abs(ts1 - ts2) end)
  end

  def take_period(positions, start_time, stop_time) do
    Enum.filter(positions, fn [ts | _] -> ts >= start_time && ts <= stop_time end)
  end

  def get_distance_of_pair({[_, lat1, lon1 | _], [_, lat2, lon2 | _]}) do
    distance_in_km(lat1, lon1, lat2, lon2)
  end

  defp degrees_to_radians(value), do: value * :math.pi() / 180.0
  defp radians_to_degrees(value), do: value * 180.0 / :math.pi()
end
