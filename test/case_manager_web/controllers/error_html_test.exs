defmodule CaseManagerWeb.ErrorHTMLTest do
  use CaseManagerWeb.ConnCase, async: true

  # Bring render_to_string/4 for testing custom views
  import Phoenix.Template, only: [render_to_string: 4]

  describe "Error" do
    test "renders 404.html" do
      document =
        render_to_string(CaseManagerWeb.ErrorHTML, "404", "html", [])
        |> LazyHTML.from_document()

      assert document |> LazyHTML.query("#error-message") |> LazyHTML.text() =~
               "Sorry, the page you are looking for does not exist."

      assert document |> LazyHTML.query("#error-page-brand") |> LazyHTML.text() =~
               "Civil Case Manager"

      assert_one(document, ~s(link[rel="shortcut icon"][href="/favicon.ico"]))
    end

    test "renders 500.html" do
      message =
        render_to_string(CaseManagerWeb.ErrorHTML, "500", "html", [])
        |> LazyHTML.from_document()
        |> LazyHTML.query("#error-message")
        |> LazyHTML.text()

      assert message =~ "The application could not process your request."
      assert message =~ "Please let the administrators know"
    end

    test "renders 404.html for invalid path" do
      conn = build_conn()
      conn = get(conn, "/INVALID")

      message =
        conn
        |> html_response(404)
        |> LazyHTML.from_document()
        |> LazyHTML.query("#error-message")
        |> LazyHTML.text()

      assert message =~ "Sorry, the page you are looking for does not exist."
    end
  end

  defp assert_one(document, selector) do
    assert document |> LazyHTML.query(selector) |> Enum.count() == 1
  end
end
