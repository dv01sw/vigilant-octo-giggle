defmodule CaseManager.Cases.CaseNameToolsTest do
  use ExUnit.Case, async: true
  import CaseManager.Cases.CaseNameTools
  alias CaseManager.Cases.CaseNameTools.CaseName

  test "uses the requested strictness when looking for incomplete identifiers" do
    assert "AP0056-2025" =~ case_name_regex()
    refute "AP56" =~ case_name_regex()
    assert "AP56" =~ case_name_regex(true)
    assert "AP56-2025" =~ medium_strict_case_name_regex()
    refute "noise" =~ medium_strict_case_name_regex()
  end

  test "keeps a suffix when parsing, and uses different calendar types for a missing year" do
    assert [%CaseName{suffix: "2"} = name] = parse_case_names("AP0056.2-2025")
    assert format_case_name(name) == "AP0056-2025"

    without_year = %{name | year: nil}
    assert format_case_names([without_year], ~D[2024-01-01]) == ["AP0056-2024"]
    assert format_case_names([without_year], ~N[2023-01-01 10:00:00]) == ["AP0056-2023"]
    assert parse_case_names(nil) == nil
  end

  describe "strict_case_name_only_regex/0" do
    test "matches valid case names" do
      assert "EB1234-2023" =~ strict_case_name_only_regex()
      assert "3SC5678.1-2024" =~ strict_case_name_only_regex()
      assert "AP9012-2025" =~ strict_case_name_only_regex()
    end

    test "does not match invalid case names" do
      refute "InvalidCase" =~ strict_case_name_only_regex()
      # Too few digits
      refute "EB123-2023" =~ strict_case_name_only_regex()
      # Too many digits
      refute "EB12345-2023" =~ strict_case_name_only_regex()
    end
  end

  describe "strict_case_name_regex/0" do
    test "matches case names within text" do
      assert "Some text EB1234-2023 more text" =~ strict_case_name_regex()
      assert "Case 3SC5678.1-2024 details" =~ strict_case_name_regex()
    end
  end

  describe "valid_case_name?/1" do
    test "returns true for valid case names" do
      assert valid_case_name?("EB1234-2023")
      assert valid_case_name?("3SC5678.1-2024")
      # With whitespace
      assert valid_case_name?(" EB1234-2023 ")
    end

    test "returns false for invalid case names" do
      refute valid_case_name?("InvalidCase")
      # Too few digits
      refute valid_case_name?("EB123-2023")
      # Too many digits
      refute valid_case_name?("EB12345-2023")
    end
  end

  describe "valid_case_names?/1" do
    test "returns true for valid case names separated by slashes" do
      assert valid_case_names?("EB1234-2023/AP5678-2024")
      # With whitespace
      assert valid_case_names?(" EB1234-2023 / AP5678-2024 ")
    end

    test "returns false if any case name is invalid" do
      refute valid_case_names?("EB1234-2023/InvalidCase")
      # Too few digits
      refute valid_case_names?("EB1234-2023/AP567")
    end
  end

  describe "parse_case_names/2" do
    test "returns empty list for no matches" do
      assert parse_case_names("No case here") == []
    end

    test "ignores identifier late in text" do
      assert parse_case_names(
               "No case here. No case here. No case here. No case here.No case here. No case here.No case here. No case here.No case here. No case here. DC09 "
             ) == []
    end

    test "returns list of one CaseName for single match" do
      assert parse_case_names("EB1234-2023") == [
               %CaseName{
                 classification: "EB",
                 counter: 1234,
                 suffix: nil,
                 year: 2023
               }
             ]
    end

    test "returns multiple CaseNames for multiple matches" do
      assert parse_case_names("EB1234-2023 and AP5678-2024") == [
               %CaseName{
                 classification: "EB",
                 counter: 1234,
                 suffix: nil,
                 year: 2023
               },
               %CaseName{
                 classification: "AP",
                 counter: 5678,
                 suffix: nil,
                 year: 2024
               }
             ]
    end

    test "returns multiple CaseNames for multiple matches with ambigous" do
      assert parse_case_names("EB1234-2023 and ADC5678-2024") == [
               %CaseName{
                 classification: "EB",
                 counter: 1234,
                 suffix: nil,
                 year: 2023
               },
               %CaseName{
                 classification: "ADC",
                 counter: 5678,
                 suffix: nil,
                 year: 2024
               }
             ]
    end

    test "returns multiple case names if present" do
      assert parse_case_names("EB1234-2023/AP5678-2024") == [
               %CaseName{
                 classification: "EB",
                 counter: 1234,
                 suffix: nil,
                 year: 2023
               },
               %CaseName{
                 classification: "AP",
                 counter: 5678,
                 suffix: nil,
                 year: 2024
               }
             ]

      assert parse_case_names("DC1001-2025 / AP123-2025", loose: true) == [
               %CaseName{
                 classification: "DC",
                 counter: 1001,
                 suffix: nil,
                 year: 2025
               },
               %CaseName{
                 classification: "AP",
                 counter: 123,
                 suffix: nil,
                 year: 2025
               }
             ]
    end

    test "handles loose matches when loose=true" do
      assert parse_case_names("EB 23 matches AP456", loose: true) == [
               %CaseName{
                 classification: "EB",
                 counter: 23,
                 suffix: nil,
                 year: nil
               },
               %CaseName{
                 classification: "AP",
                 counter: 456,
                 suffix: nil,
                 year: nil
               }
             ]
    end

    test "returns empty list for invalid case names" do
      assert parse_case_names("InvalidCase") == []
      assert parse_case_names("No case here") == []
      assert parse_case_names("Just some random text") == []
    end
  end

  describe "format_case_names/2" do
    test "formats single CaseName correctly" do
      case_id = %CaseName{
        classification: "EB",
        counter: 1234,
        year: 2023
      }

      assert format_case_name(case_id) == "EB1234-2023"
    end

    test "formats CaseName with missing year using fallback" do
      case_id = %CaseName{
        classification: "AP",
        counter: 56,
        year: nil
      }

      assert format_case_name(case_id, ~U[2023-01-01 00:00:00Z]) == "AP0056-2023"
    end

    test "formats list of CaseNames correctly" do
      case_ids = [
        %CaseName{
          classification: "EB",
          counter: 1234,
          year: 2023
        },
        %CaseName{
          classification: "AP",
          counter: 56,
          year: nil
        }
      ]

      assert format_case_names(case_ids, ~U[2023-01-01 00:00:00Z]) |> join_case_names() ==
               "EB1234-2023 / AP0056-2023"
    end

    test "pads counter to 4 digits" do
      case_id = %CaseName{
        classification: "DC",
        counter: 7,
        year: 2024
      }

      assert format_case_name(case_id) == "DC0007-2024"
    end

    test "uppercases prefix" do
      case_id = %CaseName{
        classification: "eb",
        counter: 1234,
        year: 2023
      }

      assert format_case_name(case_id) == "EB1234-2023"
    end
  end

  describe "remove_struck_text/1" do
    test "removes single struck text section" do
      assert remove_struck_text("This is ~~struck~~ text") == "This is  text"
    end

    test "removes multiple struck text sections" do
      assert remove_struck_text("This ~~is~~ some ~~struck~~ text") ==
               "This  some  text"
    end

    test "handles unclosed strike" do
      assert remove_struck_text("This is ~~unstruck text") ==
               "This is unstruck text"
    end

    test "handles empty string" do
      assert remove_struck_text("") == ""
    end

    test "handles string without strikes" do
      assert remove_struck_text("No strikes here") == "No strikes here"
    end

    test "handles complex case with multiple strikes" do
      input = "This ~~is~~ a ~~test~~ of the ~~strike~~ system"
      expected = "This  a  of the  system"
      assert remove_struck_text(input) == expected
    end
  end
end
