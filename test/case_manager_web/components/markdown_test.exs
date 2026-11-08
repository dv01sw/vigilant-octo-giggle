defmodule CaseManagerWeb.Components.MarkdownTest do
  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest

  alias CaseManagerWeb.CoreComponents

  test "renders markdown, line breaks, tables and sanitized HTML" do
    document =
      render_component(&CoreComponents.markdown/1, %{
        text: """
        First line
        Second line

        | Name | Value |
        | --- | --- |
        | One | Two |

        <strong>Allowed</strong><script>alert('unsafe')</script>
        """
      })
      |> LazyHTML.from_fragment()

    assert document |> LazyHTML.query(".markdown p br") |> LazyHTML.to_tree() != []
    assert document |> LazyHTML.query(".markdown table td") |> LazyHTML.to_tree() != []
    assert document |> LazyHTML.query(".markdown strong") |> LazyHTML.to_tree() != []
    assert document |> LazyHTML.query(".markdown script") |> LazyHTML.to_tree() == []
  end
end
