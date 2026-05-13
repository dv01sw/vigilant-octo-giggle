defmodule CaseManager.Cases.CaseNameTools do
  defmodule CaseName do
    @moduledoc """
    Struct representing a parsed case ID. counter and year are Integers
    """
    defstruct [:classification, :counter, :suffix, :year]
  end

  def valid_case_prefixes() do
    Application.get_env(:case_manager, :valid_case_prefixes, ["ADC", "DC", "AP", "3SC", "EB"])
  end

  @doc """
  Returns a regex that matches strings containing a case identifier

  The regex will match case identifiers in the format:
  Prefix(4 digits)[.(1-2 digits)]-(4 digit year)

  Where Prefix can be any of the allowed prefixes (can be customized in config)

  Examples:
  - "AP1234-2023"
  - "EB5678.1-2024"
  - "Some text DC9012-2025 more text"
  """
  def strict_case_name_regex(),
    do: ~r/(#{Enum.join(valid_case_prefixes(), "|")})(\d{4})(?:\.(\d{1,2}))?-(\d{4})/

  @doc """
  Returns a regex that matches a string containing ONLY a case identifier
  as it is described above.
  """
  def strict_case_name_only_regex(),
    do: ~r/^(#{Enum.join(valid_case_prefixes(), "|")})(\d{4})(?:\.(\d{1,2}))?-(\d{4})$/

  @doc """
  Returns a regex that matches strings containing a case identifier

  The regex will match case identifiers in the format:
  Prefix(2-4 digits)[.(1-2 digits)]-(4 digit year)

  Where Prefix can be any of the allowed prefixes (can be customized in config)

  Examples:
  - "AP1234-2023"
  - "EB5678.1-2024"
  - "Some text DC9012-2025 more text"
  """
  def medium_strict_case_name_regex(),
    do: ~r/(#{Enum.join(valid_case_prefixes(), "|")})(\d{2,4})(?:\.(\d{1,2}))?-(\d{4})/

  @doc """
  Returns a regex that matches strings containing a case identifier,
  even if not cleanly matching

  The regex will match case identifiers in the format:
  Prefix(3-4 digits)[.(1-2 digits)]-(4 digit year)

  Where Prefix can be any of the allowed prefixes (can be customized in config)

  Examples:
  - "AP234-2023"
  - "EB568"
  - "Some text DC9012-2025 more text"
  """
  def loose_case_name_regex(),
    do: ~r/(#{Enum.join(valid_case_prefixes(), "|")}) {0,1}(\d{2,4})(?:\.(\d{1,2}))?(?:-(\d{4}))?/

  @doc """
  Helper that returns either the strict or loose case name regex.

  Refer to strict_case_name_regex\0 and loose_case_name_regex\0 for details.
  """
  def case_name_regex(loose \\ false) do
    if loose, do: loose_case_name_regex(), else: strict_case_name_regex()
  end

  @doc """
  Validates if a string is a properly formatted case name

  ## Examples

      iex> valid_case_name?("EB1234-2023")
      true

      iex> valid_case_name?("InvalidCase")
      false

      iex> valid_case_name?(" EB1234-2023 ")
      true
  """
  def valid_case_name?(part) do
    trimmed_part = String.trim(part)
    String.match?(trimmed_part, strict_case_name_only_regex())
  end

  @doc """
  Validates if a string contains multiple valid case names separated by slashes

  ## Examples

      iex> valid_case_names?("EB1234-2023/AP5678-2024")
      true

      iex> valid_case_names?("EB1234-2023/InvalidCase")
      false

      iex> valid_case_names?(" EB1234-2023 / AP5678-2024 ")
      true
  """
  def valid_case_names?(string) do
    parts = String.split(string, "/")
    Enum.all?(parts, &valid_case_name?/1)
  end

  @doc """
  Extracts all case IDs from a message returning a list of CaseName structs

  ## Parameters
    - message: The string to search for case IDs
    - loose: If true, uses looser matching rules (default: false)

  ## Returns
    - List of CaseName structs for matches found
    - Empty list if no matches found
    - nil if input is nil

  ## Examples

      iex> parse_case_names("EB1234-2023")
      [%CaseName{classification: "EB", counter: "1234", suffix: nil, year: "2023"}]

      iex> parse_case_names("Case 3SC567.1-2024")
      [%CaseName{classification: "3SC", counter: "567", suffix: "1", year: "2024"}]

      iex> parse_case_names("No case here")
      []

      iex> parse_case_names("EB1234-2023 / AP5678-2024")
      [
        %CaseName{classification: "EB", counter: "1234", suffix: nil, year: "2023"},
        %CaseName{classification: "AP", counter: "5678", suffix: nil, year: "2024"}
      ]

      iex> parse_case_names("AP234-2023", true)
      [%CaseName{classification: "AP", counter: "234", suffix: nil, year: "2023"}]

      iex> parse_case_names("EB568", true)
      [%CaseName{classification: "EB", counter: "568", suffix: nil, year: nil}]

      iex> parse_case_names("Invalid text with no case")
      []
  """
  def parse_case_names(message, options \\ [])

  def parse_case_names(nil, _options), do: nil

  def parse_case_names(message, options) when is_binary(message) do
    loose = Keyword.get(options, :loose, false)
    remove_struck_text = Keyword.get(options, :remove_struck_text, false)

    message = if remove_struck_text, do: remove_struck_text(message), else: message

    Regex.scan(case_name_regex(loose), message)
    |> Enum.map(fn match -> handle_match(match, loose) end)
    |> Enum.reject(&is_nil/1)
  end

  defp handle_match([_all, classification, counter, "", year], _loose) do
    %CaseName{
      classification: classification,
      counter: String.to_integer(counter),
      suffix: nil,
      year: String.to_integer(year)
    }
  end

  defp handle_match([_all, classification, counter, suffix, year], _loose) do
    %CaseName{
      classification: classification,
      counter: String.to_integer(counter),
      suffix: suffix,
      year: String.to_integer(year)
    }
  end

  defp handle_match([_all, classification, counter], true) do
    %CaseName{
      classification: classification,
      counter: String.to_integer(counter),
      suffix: nil,
      year: nil
    }
  end

  defp handle_match(_other, _loose), do: nil

  @doc """
  Formats a CaseName or list of CaseNames into standardized case name strings.

  ## Parameters
    - case_id: A single CaseName struct or list of CaseName structs
    - fallback_date: DateTime used for year if case ID has no year

  ## Returns
    - String or list of strings in format "PREFIX0000-YYYY"

  ## Examples
      iex> format_case_name(%CaseName{classification: "EB", counter: "1234", year: "2023"})
      "EB1234-2023"

  """
  def format_case_name(case_id, fallback_date \\ nil)

  def format_case_name(
        %CaseName{classification: prefix, counter: num, year: year},
        fallback_date
      ) do
    year = year || get_year(fallback_date)
    "#{String.upcase(prefix)}#{num |> Integer.to_string() |> String.pad_leading(4, "0")}-#{year}"
  end

  @doc """
  Formats a list of CaseNames into standardized case name strings.

  ## Parameters
    - case_id: A list of CaseName structs
    - fallback_date: DateTime used for year if case ID has no year

  ## Returns
    - String or list of strings in format "PREFIX0000-YYYY"

  ## Examples
      iex> format_case_names([%CaseName{classification: "AP", counter: "56", year: nil}], ~U[2023-01-01 00:00:00Z])
      ["AP0056-2023"]
  """
  def format_case_names(name_list, fallback_date \\ nil) do
    Enum.map(name_list, &format_case_name(&1, fallback_date))
  end

  @doc """
  Joins case names into a single string separated by " / ".

  ## Parameters

  - `name_list` - List of terms representing case names.

  ## Returns

  - A single string with case names joined by " / ".
  - An empty string is returned if `name_list` contains zero elements.

  ## Examples

  ```elixir
  iex> join_case_names(["case1", "case2"])
  "case1 / case2"

  iex> join_case_names([])
  ""
  """
  def join_case_names(name_list) when is_list(name_list) do
    Enum.join(name_list, " / ")
  end

  # Extracts year from a Date or DateTime struct
  def get_year(%Date{year: year}), do: year
  def get_year(%DateTime{year: year}), do: year
  def get_year(%NaiveDateTime{year: year}), do: year

  # def remove_struck_text(text), do: text

  def remove_struck_text(text) do
    parts = String.split(text, "~~")
    len = length(parts)

    # If length is odd is closed match, if not its open and we need to append the last element in the end
    odd = rem(len, 2) != 0

    remove_struck_text(parts, odd)
  end

  def remove_struck_text(parts, false = _odd) do
    len = length(parts)
    {list, tail} = Enum.split(parts, len - 1)
    remove_struck_text(list, true) <> hd(tail)
  end

  def remove_struck_text(parts, true = _odd) do
    Enum.take_every(parts, 2) |> Enum.join()
  end
end
