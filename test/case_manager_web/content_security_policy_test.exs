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

  # form-action does not fall back to default-src, so it must be set explicitly.
  test "browser CSP restricts form submissions to the app's own origin" do
    csp = CaseManagerWeb.ContentSecurityPolicy.browser()

    assert directive(csp, "form-action") == "form-action 'self'"
  end

  test "reduced browser CSP restricts form submissions to the app's own origin" do
    csp = CaseManagerWeb.ContentSecurityPolicy.reduced_browser()

    assert directive(csp, "form-action") == "form-action 'self'"
  end

  defp directive(csp, name) do
    csp
    |> String.split(";")
    |> Enum.map(&String.trim/1)
    |> Enum.find(&String.starts_with?(&1, name <> " "))
  end
end
