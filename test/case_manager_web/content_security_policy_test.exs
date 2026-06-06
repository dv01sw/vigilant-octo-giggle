defmodule CaseManagerWeb.ContentSecurityPolicyTest do
  use ExUnit.Case, async: true

  test "browser CSP disallows inline scripts and event handlers" do
    csp = CaseManagerWeb.ContentSecurityPolicy.browser()

    refute directive(csp, "script-src") =~ "'unsafe-inline'"
    assert directive(csp, "script-src") == "script-src 'self' 'unsafe-eval' blob:"
    assert directive(csp, "script-src-attr") == "script-src-attr 'none'"
    assert directive(csp, "script-src-elem") == "script-src-elem 'self' blob:"
  end

  test "reduced browser CSP disallows inline scripts and event handlers" do
    csp = CaseManagerWeb.ContentSecurityPolicy.reduced_browser()

    refute directive(csp, "script-src") =~ "'unsafe-inline'"
    assert directive(csp, "script-src") == "script-src 'self' 'unsafe-eval' blob:"
    assert directive(csp, "script-src-attr") == "script-src-attr 'none'"
    assert directive(csp, "script-src-elem") == "script-src-elem 'self' blob:"
  end

  defp directive(csp, name) do
    csp
    |> String.split(";")
    |> Enum.map(&String.trim/1)
    |> Enum.find(&String.starts_with?(&1, name <> " "))
  end
end
