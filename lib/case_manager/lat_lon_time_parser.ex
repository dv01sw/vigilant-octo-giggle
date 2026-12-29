defmodule CaseManager.LatLonTimestampParser do
  @moduledoc """
  Parses strings containing latitude, longitude, and timestamp in various formats.
  """

  require Logger

  alias CaseManager.Utils.MonthUtils

  def parse(input, defaults, shift_to_utc \\ true) do
    timestamp_defaults =
      Map.merge(
        %{hour: 0, minute: 0},
        defaults
      )

    timestamp_result =
      parse_timestamp(input)
      |> fill_components_with_defaults(timestamp_defaults)
      |> timestamp_components_to_datetime()
      |> maybe_shift_to_utc(shift_to_utc)

    {lat, lon} =
      resolve_dotted_coordinates(
        input |> replace_deg() |> extract_lat(),
        input |> replace_deg() |> extract_lon()
      )

    %{
      lat: lat,
      lon: lon,
      timestamp:
        case timestamp_result do
          {:ok, dt} -> dt
          {:error, _reason} -> nil
        end
    }
  end

  def replace_deg(input) do
    input
    |> String.replace(~r/\s*Deg\s*/i, "°")
    |> String.replace(~r/\º/i, "°")
    |> String.replace(~r/΄/i, "'")
  end

  defp extract_lat(input) do
    patterns = [
      # 35d12mN
      {~r/(\d{2,3})d(\d{2})mN/i, [:deg, :min]},
      # 38°21'18.8"N
      {~r/(\d{2,3})°(\d{2})'(\d{1,2}(?:\.\d+)?)"N/i, [:deg, :min, :sec]},
      # 34°44.928
      {~r/^(\d{2,3})°(\d{2})[.](\d{1,3})/i, [:deg, :min, :sec]},
      # 34.80(N), 12.70(E)
      {~r/^(\d{2,3})[.](\d{1,3})N*(?=,)/i, [:deg, :dotted_fraction]},
      # N 34 26 857
      {~r/N\s*(\d+)\s+(\d+)\s+(\d+)/i, [:deg, :min, :sec]},
      # N 34 35 484,
      {~r/N\s*(\d+)\s+(\d+)\s+(\d+),/i, [:deg, :min, :sec]},
      # N 3130867
      {~r/N\s*0?(\d{2})(\d{2})(\d{2,3})/i, [:deg, :min, :sec]},
      # N 31.30.45.22
      {~r/N\s*(\d+)[.](\d+)[.](\d+)[.](\d+)/i, [:deg, :min, :sec, :subsec]},
      # 34.20.300
      {~r/^(\d{2,3})[.](\d{2})[.](\d{2,3})/i, [:deg, :min, :sec]},
      # N 34.45
      {~r/N\s*(\d+)[.](\d+)/i, [:deg, :dotted_fraction]},
      # 33 03 55 or 33 11 929
      {~r/^(\d{2})\s+(\d{2})\s+(\d{2,3})/i, [:deg, :min, :sec]},
      # N 034°052'012.966"
      {~r/N\s*(\d+)°(\d+)'(\d+(?:\.\d+)?)/i, [:deg, :min, :sec]},
      # N 034 003'012.382"
      {~r/N\s*(\d+)\s+(\d+)'(\d+(?:\.\d+)?)/i, [:deg, :min, :sec]},
      # N 34 26
      {~r/N\s*(\d+)\s+(\d+)/i, [:deg, :min]},
      # 3308
      {~r/^(\d{2})(\d{2})/i, [:deg, :min]}
    ]

    Enum.reduce_while(patterns, nil, fn {regex, keys}, _ ->
      case Regex.run(regex, input) do
        nil ->
          {:cont, nil}

        [_ | captures] ->
          result = build_coordinates(keys, captures)
          {:halt, result}
      end
    end)
  end

  defp extract_lon(input) do
    patterns = [
      # 012d53mE
      {~r/(\d{2,3})d(\d{2})mE/i, [:deg, :min]},
      # 18°41'43.4"E
      {~r/(\d{2,3})°(\d{2})'(\d{1,2}(?:\.\d+)?)"E/i, [:deg, :min, :sec]},
      # 11°50.101
      {~r/,\s*(\d{2,3})°(\d{2})[.](\d{1,3})/i, [:deg, :min, :sec]},
      # 34.80(N), 12.70(E)
      {~r/,\s*(\d{2,3})[.](\d{1,3})E*(?=,|\s|$)/i, [:deg, :dotted_fraction]},
      # E 11 55 126
      {~r/E\s*(\d+)\s+(\d+)\s+(\d+)/i, [:deg, :min, :sec]},
      # E 01328543
      {~r/E\s*0?(\d{2})(\d{2})(\d{3})/i, [:deg, :min, :sec]},
      # E 025.10.40
      {~r/E\s*(\d+)[.](\d+)[.](\d+)/i, [:deg, :min, :sec]},
      # 12 24 146 @ (longitude followed by @) - using positive lookahead
      {~r/(\d{2})\s+(\d{2})\s+(\d{2,3})(?=\s*@)/i, [:deg, :min, :sec]},
      # 10.13.750 (after another decimal format)
      {~r/(?:\d+[.]\d+[.]\d+)\s+(\d+)[.](\d+)[.](\d+)/i, [:deg, :min, :sec]},
      # E 10.25
      {~r/E\s*(\d+)[.](\d+)/i, [:deg, :dotted_fraction]},
      # 25 34 29
      {~r/[,\s]0?(\d{2})\s+(\d{2})\s+(\d{2}(?:\.\d+)?)\s*@/i, [:deg, :min, :sec]},
      # E 015°008'052.699
      {~r/E\s*(\d+)°(\d+)'(\d+(?:\.\d+)?)/i, [:deg, :min, :sec]},
      # E 023 010'033.943"
      {~r/E\s*(\d+)\s+(\d+)'(\d+(?:\.\d+)?)/i, [:deg, :min, :sec]},
      # E 012 28
      {~r/E\s*(\d+)\s+(\d+)/i, [:deg, :min]},
      # 01226
      {~r/[\/](\d{2})(\d{2,3})/i, [:deg, :min]}
    ]

    Enum.reduce_while(patterns, nil, fn {regex, keys}, _ ->
      case Regex.run(regex, input) do
        nil ->
          {:cont, nil}

        [_ | captures] ->
          result = build_coordinates(keys, captures)
          {:halt, result}
      end
    end)
  end

  defp build_coordinates(keys, captures) do
    Enum.zip(keys, captures)
    |> Enum.reduce(%{}, fn
      {:deg, value}, acc ->
        Map.put(acc, :deg, parse_int(value))

      {:min, value}, acc ->
        Map.put(acc, :min, parse_int(value))

      # Kept as the raw digits until resolve_dotted_coordinates/2 knows
      # whether they are minutes or a decimal fraction.
      {:dotted_fraction, value}, acc ->
        Map.put(acc, :dotted_fraction, value)

      {:sec, value}, acc ->
        Map.put(acc, :sec, value |> parse_float() |> fix_decimal_sec())

      {:subsec, value}, acc ->
        sec = Map.get(acc, :sec, 0)
        Map.put(acc, :sec, parse_float("#{trunc(sec)}.#{value}"))
    end)
  end

  # "34.45" is usually degrees and minutes, but a fraction of 60 or more
  # cannot be minutes. A message never mixes the two, so when either
  # coordinate cannot be minutes, both are decimal degrees.
  defp resolve_dotted_coordinates(lat, lon) do
    decimal? = Enum.any?([lat, lon], &fraction_cannot_be_minutes?/1)
    {resolve_dotted(lat, decimal?), resolve_dotted(lon, decimal?)}
  end

  defp fraction_cannot_be_minutes?(%{dotted_fraction: fraction}),
    do: String.to_integer(fraction) >= 60

  defp fraction_cannot_be_minutes?(_), do: false

  defp resolve_dotted(%{deg: deg, dotted_fraction: fraction}, true),
    do: decimal_to_dms(String.to_float("#{deg}.#{fraction}"))

  defp resolve_dotted(%{deg: deg, dotted_fraction: fraction}, false),
    do: %{deg: deg, min: String.to_integer(fraction)}

  defp resolve_dotted(coordinates, _decimal?), do: coordinates

  def parse_timestamp(input) do
    patterns = [
      # "2024-01-20T19:40:00Z"
      {
        ~r/(\d{4})-(\d{2})-(\d{2})T(\d{2}):(\d{2}):(\d{2})(Z)/,
        [:year, :month, :day, :hour, :minute, :second, :time_zone]
      },
      # "2024-01-20T19:40:00"
      {
        ~r/(\d{4})-(\d{2})-(\d{2})T(\d{2}):(\d{2}):(\d{2})/,
        [:year, :month, :day, :hour, :minute, :second]
      },
      # "17.03.2023"
      {
        ~r/^(\d{1,2})[.](\d{1,2})[.](\d{4})$/,
        [:day, :month, :year]
      },
      # "17:12:06Z 05.09.24"
      {
        ~r/(\d{2}):(\d{2})(?::\d{2})?(CEST|CET|Z|ZULU)\s+(\d{1,2})[.](\d{1,2})[.](\d{2})/,
        [:hour, :minute, :time_zone, :day, :month, :short_year]
      },
      # "01.05.2023 10:30"
      {
        ~r/(\d{1,2})[.](\d{1,2})[.](\d{4})\s+(\d{1,2}):(\d{2})/,
        [:day, :month, :year, :hour, :minute]
      },
      # "09/29/24"
      {
        ~r/(\d{1,2})\/(\d{1,2})\/(\d{2})/,
        [:day, :month, :short_year]
      },
      # "09/26/2024"
      {
        ~r/(\d{1,2})\/(\d{1,2})\/(\d{4})/,
        [:day, :month, :year]
      },
      # "11.25 CEST 08 SEP"
      {
        ~r/(\d{2})[.](\d{2})\s*(CEST|CET|Z|ZULU)\s+(\d{1,2})\s+([A-Za-z]{3,})/i,
        [:hour, :minute, :time_zone, :day, :month_name]
      },
      # "21:20 CEST, 20 SEP"
      {
        ~r/(\d{2}):(\d{2})\s*(CEST|CET|Z|ZULU),?\s+(\d{1,2})\s+([A-Za-z]{3,})/i,
        [:hour, :minute, :time_zone, :day, :month_name]
      },
      # "18:44 08"
      {
        ~r/(\d{2}):(\d{2})\s+(\d{2})(?!\d)/,
        [:hour, :minute, :day]
      },
      # "21:25 CEST 01/09"
      {
        ~r/(\d{2}):(\d{2})(?:\s*(CEST|CET|Z|ZULU))?\s+(\d{1,2})[\/\-](\d{1,2})/,
        [:hour, :minute, :time_zone, :day, :month]
      },
      # "04:08 CEST 01 SEP"
      {
        ~r/(\d{2}):(\d{2})(?:\s*(CEST|CET|Z|ZULU))?\s+(\d{1,2})\s+([A-Za-z]{3,})/,
        [:hour, :minute, :time_zone, :day, :month_name]
      },
      # "10:20, 2 Sept"
      {
        ~r/(\d{1,2}):(\d{2})[,\s]+(\d{1,2})\s+([A-Za-z]{3,})/,
        [:hour, :minute, :day, :month_name]
      },
      # "06:38CEST 11.09.24"
      {
        ~r/(\d{2}):(\d{2})(CEST|CET|Z|ZULU)\s+(\d{1,2})[.](\d{1,2})[.](\d{2})/,
        [:hour, :minute, :time_zone, :day, :month, :short_year]
      },
      # "21:24 CEST"
      {
        ~r/(\d{2}):(\d{2})\s*(CEST|CET|Z|ZULU)$/,
        [:hour, :minute, :time_zone]
      },
      # "21:24"
      {
        ~r/(\d{2}):(\d{2})$/,
        [:hour, :minute]
      }
    ]

    Enum.reduce_while(patterns, nil, fn {regex, keys}, _ ->
      case Regex.run(regex, input) do
        nil ->
          {:cont, nil}

        [_ | captures] ->
          timestamp = build_timestamp_components(keys, captures)
          {:halt, timestamp}
      end
    end)
  end

  def fill_components_with_defaults(nil, defaults) do
    defaults
  end

  def fill_components_with_defaults(timestamp_map, defaults) do
    # Only merge default values for keys that exist in defaults, but
    # dont overwrite defaults with null.
    Map.merge(
      defaults,
      timestamp_map,
      fn _key, default_value, timestamp_value ->
        timestamp_value || default_value
      end
    )
  end

  def timestamp_components_to_datetime(
        %{
          :day => day,
          :hour => hour,
          :minute => minute,
          :month => month,
          :time_zone => time_zone,
          :year => year
        } = input
      ) do
    time_zone =
      String.replace(time_zone, "Z", "UTC")
      |> String.replace("CEST", "Europe/Rome")
      |> String.replace("CET", "Europe/Rome")
      |> String.replace("ZULU", "UTC")

    # Switch month and day if month > 12 and day <= 12
    {final_month, final_day} =
      if month > 12 and day <= 12 do
        {day, month}
      else
        {month, day}
      end

    # Set timezone to UTC if both hour and minute are , in order to preserve the date when time is not known.
    time_zone =
      if hour == 0 and minute == 0 do
        "UTC"
      else
        time_zone
      end

    with {:ok, naive} <- NaiveDateTime.new(year, final_month, final_day, hour, minute, 0),
         {:ok, datetime} <- DateTime.from_naive(naive, time_zone) do
      {:ok, datetime}
    else
      {:error, reason} ->
        Logger.warning(
          "Error creating DateTime object from #{inspect(input)}: #{inspect(reason)}"
        )

        {:error, reason}
    end
  end

  def timestamp_components_to_datetime(_), do: {:error, :invalid_components}

  def maybe_shift_to_utc({:error, reason}, _), do: {:error, reason}
  def maybe_shift_to_utc(nil, _), do: {:error, :no_datetime}

  def maybe_shift_to_utc({:ok, datetime}, true) do
    case DateTime.shift_zone(datetime, "Etc/UTC") do
      {:ok, shifted} -> {:ok, shifted}
      {:error, reason} -> {:error, reason}
    end
  end

  def maybe_shift_to_utc({:ok, datetime}, false), do: {:ok, datetime}

  # Function only returns if complete input was given

  defp build_timestamp_components(keys, captures) do
    # First build the map from captures
    Enum.zip(keys, captures)
    |> Enum.reduce(%{}, fn
      {:month_name, value}, acc -> Map.put(acc, :month, resolve_month(value))
      {:hour, value}, acc -> Map.put(acc, :hour, parse_int(value))
      {:minute, value}, acc -> Map.put(acc, :minute, parse_int(value))
      {:day, value}, acc -> Map.put(acc, :day, parse_int(value))
      {:month, value}, acc -> Map.put(acc, :month, parse_int(value))
      {:short_year, value}, acc -> Map.put(acc, :year, 2000 + parse_int(value))
      {:year, value}, acc -> Map.put(acc, :year, parse_int(value))
      {:second, value}, acc -> Map.put(acc, :second, parse_int(value))
      {key, value}, acc -> Map.put(acc, key, value)
    end)
  end

  defp parse_int(str) when is_binary(str) do
    {int, _} = Integer.parse(str)
    int
  end

  defp parse_int(int), do: int

  defp parse_float(str) when is_binary(str) do
    {float, _} = Float.parse(str)
    float
  end

  defp parse_float(num), do: num

  defp fix_decimal_sec(sec) when sec >= 60 do
    {min, _} = Float.parse("0.#{trunc(sec)}")
    round(min * 60)
  end

  defp fix_decimal_sec(sec), do: sec

  defp decimal_to_dms(decimal) do
    total_seconds = round(decimal * 3600)

    %{
      deg: div(total_seconds, 3600),
      min: total_seconds |> rem(3600) |> div(60),
      sec: rem(total_seconds, 60)
    }
  end

  # credo:disable-for-next-line
  defp resolve_month(month) when is_binary(month) do
    MonthUtils.resolve_month(month)
  end
end
