defmodule CaseManager.Cases.CaseNameToolsTest do
  use ExUnit.Case, async: true
  alias CaseManager.Cases.CaseNameTools

  describe "strict_case_name_only_regex/0" do
    test "matches valid case names" do
      assert "EB1234-2023" =~ CaseNameTools.strict_case_name_only_regex()
      assert "3SC5678.1-2024" =~ CaseNameTools.strict_case_name_only_regex()
      assert "AP9012-2025" =~ CaseNameTools.strict_case_name_only_regex()
    end

    test "does not match invalid case names" do
      refute "InvalidCase" =~ CaseNameTools.strict_case_name_only_regex()
      # Too few digits
      refute "EB123-2023" =~ CaseNameTools.strict_case_name_only_regex()
      # Too many digits
      refute "EB12345-2023" =~ CaseNameTools.strict_case_name_only_regex()
    end
  end

  describe "strict_case_name_regex/0" do
    test "matches case names within text" do
      assert "Some text EB1234-2023 more text" =~ CaseNameTools.strict_case_name_regex()
      assert "Case 3SC5678.1-2024 details" =~ CaseNameTools.strict_case_name_regex()
    end
  end

  describe "valid_case_name?/1" do
    test "returns true for valid case names" do
      assert CaseNameTools.valid_case_name?("EB1234-2023")
      assert CaseNameTools.valid_case_name?("3SC5678.1-2024")
      # With whitespace
      assert CaseNameTools.valid_case_name?(" EB1234-2023 ")
    end

    test "returns false for invalid case names" do
      refute CaseNameTools.valid_case_name?("InvalidCase")
      # Too few digits
      refute CaseNameTools.valid_case_name?("EB123-2023")
      # Too many digits
      refute CaseNameTools.valid_case_name?("EB12345-2023")
    end
  end

  describe "valid_case_names?/1" do
    test "returns true for valid case names separated by slashes" do
      assert CaseNameTools.valid_case_names?("EB1234-2023/AP5678-2024")
      # With whitespace
      assert CaseNameTools.valid_case_names?(" EB1234-2023 / AP5678-2024 ")
    end

    test "returns false if any case name is invalid" do
      refute CaseNameTools.valid_case_names?("EB1234-2023/InvalidCase")
      # Too few digits
      refute CaseNameTools.valid_case_names?("EB1234-2023/AP567")
    end
  end

  describe "parse_case_names/2" do
    test "returns empty list for no matches" do
      assert CaseNameTools.parse_case_names("No case here") == []
    end

    test "ignores identifier late in text" do
      assert CaseNameTools.parse_case_names(
               "No case here. No case here. No case here. No case here.No case here. No case here.No case here. No case here.No case here. No case here. DC09 "
             ) == []
    end

    test "returns list of one CaseName for single match" do
      assert CaseNameTools.parse_case_names("EB1234-2023") == [
               %CaseManager.Cases.CaseNameTools.CaseName{
                 classification: "EB",
                 counter: 1234,
                 suffix: nil,
                 year: 2023
               }
             ]
    end

    test "returns multiple CaseNames for multiple matches" do
      assert CaseNameTools.parse_case_names("EB1234-2023 and AP5678-2024") == [
               %CaseManager.Cases.CaseNameTools.CaseName{
                 classification: "EB",
                 counter: 1234,
                 suffix: nil,
                 year: 2023
               },
               %CaseManager.Cases.CaseNameTools.CaseName{
                 classification: "AP",
                 counter: 5678,
                 suffix: nil,
                 year: 2024
               }
             ]
    end

    test "returns multiple case names if present" do
      assert CaseNameTools.parse_case_names("EB1234-2023/AP5678-2024") == [
               %CaseManager.Cases.CaseNameTools.CaseName{
                 classification: "EB",
                 counter: 1234,
                 suffix: nil,
                 year: 2023
               },
               %CaseManager.Cases.CaseNameTools.CaseName{
                 classification: "AP",
                 counter: 5678,
                 suffix: nil,
                 year: 2024
               }
             ]

      assert CaseNameTools.parse_case_names("DC1001-2025 / AP123-2025", loose: true) == [
               %CaseManager.Cases.CaseNameTools.CaseName{
                 classification: "DC",
                 counter: 1001,
                 suffix: nil,
                 year: 2025
               },
               %CaseManager.Cases.CaseNameTools.CaseName{
                 classification: "AP",
                 counter: 123,
                 suffix: nil,
                 year: 2025
               }
             ]
    end

    test "handles loose matches when loose=true" do
      assert CaseNameTools.parse_case_names("EB 23 matches AP456", loose: true) == [
               %CaseManager.Cases.CaseNameTools.CaseName{
                 classification: "EB",
                 counter: 23,
                 suffix: nil,
                 year: nil
               },
               %CaseManager.Cases.CaseNameTools.CaseName{
                 classification: "AP",
                 counter: 456,
                 suffix: nil,
                 year: nil
               }
             ]
    end

    test "returns empty list for invalid case names" do
      assert CaseNameTools.parse_case_names("InvalidCase") == []
      assert CaseNameTools.parse_case_names("No case here") == []
      assert CaseNameTools.parse_case_names("Just some random text") == []
    end
  end

  describe "format_case_names/2" do
    test "formats single CaseName correctly" do
      case_id = %CaseManager.Cases.CaseNameTools.CaseName{
        classification: "EB",
        counter: 1234,
        year: 2023
      }

      assert CaseNameTools.format_case_names(case_id) == "EB1234-2023"
    end

    test "formats CaseName with missing year using fallback" do
      case_id = %CaseManager.Cases.CaseNameTools.CaseName{
        classification: "AP",
        counter: 56,
        year: nil
      }

      assert CaseNameTools.format_case_names(case_id, ~U[2023-01-01 00:00:00Z]) == "AP0056-2023"
    end

    test "formats list of CaseNames correctly" do
      case_ids = [
        %CaseManager.Cases.CaseNameTools.CaseName{
          classification: "EB",
          counter: 1234,
          year: 2023
        },
        %CaseManager.Cases.CaseNameTools.CaseName{
          classification: "AP",
          counter: 56,
          year: nil
        }
      ]

      assert CaseNameTools.format_case_names(case_ids, ~U[2023-01-01 00:00:00Z]) ==
               "EB1234-2023 / AP0056-2023"
    end

    test "pads counter to 4 digits" do
      case_id = %CaseManager.Cases.CaseNameTools.CaseName{
        classification: "DC",
        counter: 7,
        year: 2024
      }

      assert CaseNameTools.format_case_names(case_id) == "DC0007-2024"
    end

    test "uppercases prefix" do
      case_id = %CaseManager.Cases.CaseNameTools.CaseName{
        classification: "eb",
        counter: 1234,
        year: 2023
      }

      assert CaseNameTools.format_case_names(case_id) == "EB1234-2023"
    end
  end

  describe "parse_and_format_case_names_as_string/2" do
    test "returns correct name" do
      assert CaseNameTools.parse_and_format_case_names_as_string(
               "AP123",
               ~U[2023-01-01 00:00:00Z]
             ) ==
               "AP0123-2023"

      assert CaseNameTools.parse_and_format_case_names_as_string(
               "AP 123",
               ~U[2023-01-01 00:00:00Z]
             ) ==
               "AP0123-2023"

      assert CaseNameTools.parse_and_format_case_names_as_string(
               "123-2024",
               ~U[2023-01-01 00:00:00Z]
             ) ==
               ""

      assert CaseNameTools.parse_and_format_case_names_as_string(
               "123-2024-extra",
               ~U[2023-01-01 00:00:00Z]
             ) ==
               ""
    end
  end

  describe "remove_struck_text/1" do
    test "removes single struck text section" do
      assert CaseNameTools.remove_struck_text("This is ~~struck~~ text") == "This is  text"
    end

    test "removes multiple struck text sections" do
      assert CaseNameTools.remove_struck_text("This ~~is~~ some ~~struck~~ text") ==
               "This  some  text"
    end

    test "handles unclosed strike" do
      assert CaseNameTools.remove_struck_text("This is ~~unstruck text") ==
               "This is unstruck text"
    end

    test "handles empty string" do
      assert CaseNameTools.remove_struck_text("") == ""
    end

    test "handles string without strikes" do
      assert CaseNameTools.remove_struck_text("No strikes here") == "No strikes here"
    end

    test "handles complex case with multiple strikes" do
      input = "This ~~is~~ a ~~test~~ of the ~~strike~~ system"
      expected = "This  a  of the  system"
      assert CaseNameTools.remove_struck_text(input) == expected
    end
  end

  describe "parse_and_format_case_names/2" do
    test "extracts DC case numbers" do
      date = ~D[2025-01-01]
      assert ["DC1234-2025"] == CaseNameTools.parse_and_format_case_names("Case DC1234", date)
    end

    test "extracts EB case numbers" do
      date = ~D[2025-01-01]
      assert ["EB0056-2025"] == CaseNameTools.parse_and_format_case_names("EB 56", date)
    end

    test "extracts 3SC case numbers" do
      date = ~D[2025-01-01]
      assert ["3SC0789-2025"] == CaseNameTools.parse_and_format_case_names("3SC789", date)
    end

    test "extracts multiple case numbers" do
      date = ~D[2025-01-01]

      assert ["DC1234-2025", "EB0056-2025"] ==
               CaseNameTools.parse_and_format_case_names("DC1234 / EB56", date)
    end

    test "returns empty list when no case numbers found" do
      date = ~D[2025-01-01]
      assert [] == CaseNameTools.parse_and_format_case_names("No cases here", date)
    end
  end
end
