defmodule CaseManager.CountryCodesTest do
  use ExUnit.Case, async: true
  alias CaseManager.CountryCodes

  describe "find_key_for_value/2" do
    test "returns key for matching value" do
      assert CountryCodes.find_key_for_value(:value, key: :value) == :key
    end

    test "returns nil when value not found" do
      assert CountryCodes.find_key_for_value(:not_found, key: :value) == nil
    end

    test "handles nested lists" do
      data = [a: [b: :target], c: :other]
      assert CountryCodes.find_key_for_value(:target, data) == :b
    end

    test "returns nil for empty list" do
      assert CountryCodes.find_key_for_value(:any, []) == nil
    end
  end

  describe "get_full_name/1" do
    test "returns 'Unknown' for nil input" do
      assert CountryCodes.get_full_name(nil) == "Unknown"
    end

    test "returns full name for valid country code" do
      # Assuming US is a valid country code in the list
      assert CountryCodes.get_full_name("US") == :"United States"
    end

    test "returns Stateless for XX country code" do
      assert CountryCodes.get_full_name("XX") == :Stateless
    end
  end

  describe "get_short_codes/0" do
    test "returns a list of all country short codes" do
      short_codes = CountryCodes.get_short_codes()

      # Check that it's a list
      assert is_list(short_codes)

      # Check that it contains expected country codes
      assert :IT in short_codes
      assert :FR in short_codes
      assert :US in short_codes
      assert :GB in short_codes

      # Check that it doesn't contain invalid codes
      refute :INVALID in short_codes

      # Check that it contains the unknown code
      assert :unknown in short_codes

      # Check that it doesn't contain the category names
      refute :Unknown in short_codes
      refute :Common in short_codes
      refute :All in short_codes
    end
  end

  describe "valid_short_code?/1" do
    test "returns true for valid atom country codes" do
      assert CountryCodes.valid_short_code?(:IT)
      assert CountryCodes.valid_short_code?(:FR)
      assert CountryCodes.valid_short_code?(:US)
      assert CountryCodes.valid_short_code?(:GB)
      assert CountryCodes.valid_short_code?(:unknown)
    end

    test "returns false for invalid atom country codes" do
      refute CountryCodes.valid_short_code?(:INVALID)
      refute CountryCodes.valid_short_code?(:NOT_A_COUNTRY)
      refute CountryCodes.valid_short_code?(:XX_INVALID)
    end

    test "returns true for valid string country codes" do
      assert CountryCodes.valid_short_code?("IT")
      assert CountryCodes.valid_short_code?("FR")
      assert CountryCodes.valid_short_code?("US")
      assert CountryCodes.valid_short_code?("GB")
      assert CountryCodes.valid_short_code?("unknown")
    end

    test "returns false for invalid string country codes" do
      refute CountryCodes.valid_short_code?("INVALID")
      refute CountryCodes.valid_short_code?("NOT_A_COUNTRY")
      refute CountryCodes.valid_short_code?("XX_INVALID")
      refute CountryCodes.valid_short_code?("")
    end

    test "returns false for non-string/non-atom inputs" do
      refute CountryCodes.valid_short_code?(123)
      refute CountryCodes.valid_short_code?(nil)
      refute CountryCodes.valid_short_code?([])
      refute CountryCodes.valid_short_code?(%{})
    end
  end
end
