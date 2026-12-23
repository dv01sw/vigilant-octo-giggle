defmodule Datasources.Parsers.DateParser do
  @moduledoc """
  Parses date and time strings into DateTime structs.
  """

  @doc """
  Parses a date string and an optional time string into a DateTime.

  Raises on error.

  ## Options

    * `:tz` - The timezone to use. Defaults to "Etc/UTC".

  """
  def parse_date!(date_string, time_string \\ nil, opts \\ [])

  def parse_date!(nil, _, _), do: raise("Invalid date/time: :invalid_date_string")

  def parse_date!(date_string, time_string, opts) do
    case parse_date(date_string, time_string, opts) do
      {:ok, datetime} -> datetime
      {:error, reason} -> raise "Invalid date/time: #{inspect(reason)}"
    end
  end

  @doc """
  Parses a date string and an optional time string into a DateTime.

  Returns `{:ok, datetime}` or `{:error, reason}`.

  It handles dates in `DD.MM.YYYY`, `DD/MM/YYYY`, `DD.MM.YY`, and `DD/MM/YY` formats.
  The time string should be in `HH:MM` format. If it's invalid or not provided,
  the time is set to `00:00:00`.

  ## Options

    * `:tz` - The timezone to use. Defaults to "Etc/UTC".

  """
  def parse_date(date_string, time_string \\ nil, opts \\ [])
  def parse_date(nil, _, _), do: {:error, :invalid_date_string}

  def parse_date(date_string, time_string, opts) when is_binary(date_string) do
    {hour, minute} = parse_time_string(time_string)

    with {:ok, {day, month, year}} <- parse_date_string(date_string),
         {:ok, naive_datetime} <- NaiveDateTime.new(year, month, day, hour, minute, 0) do
      tz = Keyword.get(opts, :tz, "Etc/UTC")
      DateTime.from_naive(naive_datetime, tz)
    else
      error -> error
    end
  end

  defp parse_date_string(date_string) when is_binary(date_string) do
    case Regex.run(~r/^(\d{2})[.\/](\d{2})[.\/](\d{2,4})$/, date_string) do
      [_, day_str, month_str, year_str] ->
        day = String.to_integer(day_str)
        month = String.to_integer(month_str)
        year = String.to_integer(year_str)

        full_year = if year < 100, do: 2000 + year, else: year
        {:ok, {day, month, full_year}}

      nil ->
        {:error, :invalid_date_format}
    end
  end

  defp parse_time_string(time_string) when is_binary(time_string) do
    case Regex.run(~r/^(\d{2}):(\d{2})$/, time_string) do
      [_, hour_str, minute_str] ->
        {String.to_integer(hour_str), String.to_integer(minute_str)}

      nil ->
        {0, 0}
    end
  end

  defp parse_time_string(_), do: {0, 0}
end
