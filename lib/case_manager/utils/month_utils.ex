defmodule CaseManager.Utils.MonthUtils do
  @moduledoc """
  Utility module for month-related operations and definitions.
  """

  @month_names %{
    1 => "January",
    2 => "February",
    3 => "March",
    4 => "April",
    5 => "May",
    6 => "June",
    7 => "July",
    8 => "August",
    9 => "September",
    10 => "October",
    11 => "November",
    12 => "December"
  }

  @month_abbreviations %{
    "JAN" => 1,
    "FEB" => 2,
    "MAR" => 3,
    "APR" => 4,
    "MAY" => 5,
    "JUN" => 6,
    "JUL" => 7,
    "AUG" => 8,
    "SEP" => 9,
    "OCT" => 10,
    "NOV" => 11,
    "DEC" => 12
  }

  @doc """
  Returns a list of tuples containing month names and their corresponding numbers.
  """
  def get_month_options do
    Enum.map(@month_names, fn {number, name} -> {name, Integer.to_string(number)} end)
  end

  @doc """
  Resolves a month name or abbreviation to its corresponding number.
  Returns nil if the month cannot be resolved.
  """
  def resolve_month(month) when is_binary(month) do
    @month_abbreviations[String.upcase(String.slice(month, 0, 3))]
  end
end
