defmodule CaseManagerWeb.CommentComposerComponentTest do
  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest

  alias CaseManagerWeb.CommentComposerComponent

  test "connects the comment field, formatting toolbar, upload and text fragments" do
    socket = %Phoenix.LiveView.Socket{assigns: %{__changed__: %{}}}
    socket = Phoenix.LiveView.allow_upload(socket, :attachments, accept: [".png"])
    upload_ref = socket.assigns.uploads.attachments.ref

    html =
      render_component(&CommentComposerComponent.comment_composer/1, %{
        textarea_id: "new-comment",
        form: Phoenix.Component.to_form(%{"body" => ""}, as: :comment),
        uploads: socket.assigns.uploads,
        fragments: ["Check position"],
        placeholder: "Write a comment"
      })

    document = LazyHTML.from_fragment(html)
    assert Enum.any?(LazyHTML.query(document, "textarea#new-comment[name='comment[body]']"))
    assert Enum.any?(LazyHTML.query(document, "markdown-toolbar[for='new-comment'] md-bold"))
    assert Enum.any?(LazyHTML.query(document, "input[type=file][id='#{upload_ref}']"))

    assert Enum.any?(
             LazyHTML.query(document, "#fragment-new-comment-0[data-fragment='Check position']")
           )
  end
end
