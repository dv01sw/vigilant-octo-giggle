defmodule CaseManagerWeb.EventLive.FormSmallTest do
  use CaseManagerWeb.ConnCase, async: false

  import CaseManager.CasesFixtures
  import CaseManagerWeb.LoginUtils
  import Phoenix.LiveViewTest

  alias CaseManager.Events
  alias CaseManager.Uploads

  setup :login_admin

  test "can cancel a pending attachment before saving a case comment", %{conn: conn} do
    case_record = case_fixture()
    {:ok, view, _html} = live(conn, ~p"/cases/#{case_record}")
    upload = image_upload(view)

    render_upload(upload, "example.png", 50)
    assert has_element?(view, "#event-form .upload-entry")

    view |> element("#event-form button[phx-click='cancel-upload']") |> render_click()
    refute has_element?(view, "#event-form .upload-entry")

    view |> form("#event-form", event: %{body: "Comment without an upload"}) |> render_submit()
    assert [%{body: "Comment without an upload"}] = Events.list_events_for_case(case_record.id)
  end

  test "saves a completed attachment alongside a case comment", %{conn: conn} do
    case_record = case_fixture()
    {:ok, view, _html} = live(conn, ~p"/cases/#{case_record}")
    render_upload(image_upload(view), "example.png")

    view |> form("#event-form", event: %{body: "Comment with an upload"}) |> render_submit()

    assert [%{body: "Comment with an upload"} = event] =
             Events.list_events_for_case(case_record.id)

    assert [attachment] = CaseManager.Repo.preload(event, :attachments).attachments
    path = Uploads.local_attachment_absolute_path!(attachment.path)
    on_exit(fn -> File.rm(path) end)
    assert File.exists?(path)
    assert attachment.content_type == "image/png"
  end

  test "stores uploaded S3 keys as comment attachments", %{conn: conn} = context do
    CaseManager.S3UploadConfigHelper.put_s3_upload_config(context, %{
      host: "objects.example.org",
      bucket: "test-uploads",
      key_prefix: "event-files",
      scheme: "https",
      addressing_style: :path
    })

    case_record = case_fixture()
    {:ok, view, _html} = live(conn, ~p"/cases/#{case_record}")
    upload = image_upload(view)

    render_upload(upload, "example.png")
    view |> form("#event-form", event: %{body: "Remote attachment"}) |> render_submit()

    assert [%{body: "Remote attachment"} = event] = Events.list_events_for_case(case_record.id)

    assert [%{storage: :s3, path: key, content_type: "image/png"}] =
             CaseManager.Repo.preload(event, :attachments).attachments

    assert key =~ ~r|^event-files/[^/]+\.png$|
  end

  test "reports a disallowed attachment without attaching it to a comment", %{conn: conn} do
    case_record = case_fixture()
    {:ok, view, _html} = live(conn, ~p"/cases/#{case_record}")

    upload =
      file_input(view, "#event-form", :attachments, [
        %{name: "program.exe", content: "example", type: "application/octet-stream"}
      ])

    assert {:error, _} = render_upload(upload, "program.exe")
    assert has_element?(view, "#event-form .alert", "unacceptable file type")
  end

  test "saves a comment without a rejected attachment that is still listed", %{conn: conn} do
    case_record = case_fixture()
    {:ok, view, _html} = live(conn, ~p"/cases/#{case_record}")

    upload =
      file_input(view, "#event-form", :attachments, [
        %{name: "program.exe", content: "example", type: "application/octet-stream"}
      ])

    assert {:error, _} = render_upload(upload, "program.exe")

    view
    |> form("#event-form", event: %{body: "Comment after a rejected file"})
    |> render_submit()

    assert [event] = Events.list_events_for_case(case_record.id)
    assert event.body == "Comment after a rejected file"
    assert CaseManager.Repo.preload(event, :attachments).attachments == []
  end

  # LiveView's :accept also passes an entry whose client-sent MIME type is
  # allowed, so a crafted client could store "x.html" by claiming image/png.
  test "rejects disallowed extensions even with an allowed client type", %{conn: conn} do
    case_record = case_fixture()
    {:ok, view, _html} = live(conn, ~p"/cases/#{case_record}")

    for name <- ~w(evil.html evil.js evil.svg evil.png.html) do
      upload =
        file_input(view, "#event-form", :attachments, [
          %{name: name, content: "<script>alert(1)</script>", type: "image/png"}
        ])

      assert {:error, _} = render_upload(upload, name), name
    end

    assert has_element?(view, "#event-form .alert", "unacceptable file type")
  end

  test "rejects spoofed client types before presigning S3 uploads", %{conn: conn} = context do
    CaseManager.S3UploadConfigHelper.put_s3_upload_config(context, %{
      host: "objects.example.org",
      bucket: "test-uploads",
      scheme: "https",
      addressing_style: :path
    })

    case_record = case_fixture()
    {:ok, view, _html} = live(conn, ~p"/cases/#{case_record}")

    upload =
      file_input(view, "#event-form", :attachments, [
        %{name: "evil.html", content: "<script>alert(1)</script>", type: "image/png"}
      ])

    assert {:error, _} = render_upload(upload, "evil.html")
    assert has_element?(view, "#event-form .alert", "unacceptable file type")
  end

  test "stores the content type derived from the extension, not the client", %{conn: conn} do
    case_record = case_fixture()
    {:ok, view, _html} = live(conn, ~p"/cases/#{case_record}")

    upload =
      file_input(view, "#event-form", :attachments, [
        %{name: "scan.pdf", content: "%PDF-1.4", type: "image/png"}
      ])

    render_upload(upload, "scan.pdf")
    view |> form("#event-form", event: %{body: "PDF"}) |> render_submit()

    assert [event] = Events.list_events_for_case(case_record.id)
    assert [attachment] = CaseManager.Repo.preload(event, :attachments).attachments
    on_exit(fn -> File.rm(Uploads.local_attachment_absolute_path!(attachment.path)) end)
    assert attachment.content_type == "application/pdf"
  end

  defp image_upload(view) do
    contents = Vix.Vips.Operation.black!(2, 2) |> Image.write!(:memory, suffix: ".png")

    file_input(view, "#event-form", :attachments, [
      %{name: "example.png", content: contents, type: "image/png"}
    ])
  end
end
