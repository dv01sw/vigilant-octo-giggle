defmodule CaseManagerWeb.AttachmentControllerTest do
  use CaseManagerWeb.ConnCase, async: false

  alias CaseManager.Attachments
  alias CaseManager.Attachments.Attachment
  alias CaseManager.Repo
  alias CaseManager.S3UploadConfigHelper

  import CaseManagerWeb.LoginUtils

  test "anonymous users cannot access attachments" do
    conn = get(build_conn(), "/attachments/1/file")
    assert redirected_to(conn, 302) == ~p"/users/log-in"
  end

  describe "legacy static uploads" do
    setup [:login]

    test "does not serve files from the configured local uploads directory", %{conn: conn} do
      filename = "fallback-#{System.unique_integer([:positive])}.txt"
      path = Path.join(CaseManager.Uploads.local_uploads_dir(), filename)
      File.mkdir_p!(CaseManager.Uploads.local_uploads_dir())
      File.write!(path, "legacy upload")
      on_exit(fn -> File.rm(path) end)

      for request_path <- [
            "/priv/static/uploads/#{filename}",
            "/priv/static/uploads/#{filename}?vsn=1",
            "/priv/static/uploads/nested/#{filename}"
          ] do
        conn = get(conn, request_path)
        assert response(conn, 404)
      end
    end
  end

  describe "file/2" do
    setup [:login]

    test "serves local attachments through the app", %{conn: conn} do
      filename = "attachment-controller-test.txt"
      path = Path.join(CaseManager.Uploads.local_uploads_dir(), filename)
      File.mkdir_p!(CaseManager.Uploads.local_uploads_dir())
      File.write!(path, "hello attachment")

      on_exit(fn -> File.rm(path) end)

      {:ok, attachment} =
        Attachments.create_attachment(%{
          path: Path.join("uploads", filename),
          storage: :local,
          content_type: "text/plain"
        })

      conn = get(conn, ~p"/attachments/#{attachment.id}/file")

      assert response(conn, 200) == "hello attachment"
      assert get_resp_header(conn, "cache-control") == ["private, no-store"]
      # text/plain is not on the inline allowlist, so it is sent as a download.
      assert get_resp_header(conn, "content-type") == ["application/octet-stream"]
      assert get_resp_header(conn, "content-disposition") == ["attachment"]
    end

    test "serves allowlisted images inline in a sandbox", %{conn: conn} do
      attachment = local_attachment("inline-#{System.unique_integer([:positive])}.png", "png")

      conn = get(conn, ~p"/attachments/#{attachment.id}/file")

      assert response(conn, 200) == "png"
      assert get_resp_header(conn, "content-type") == ["image/png"]
      assert get_resp_header(conn, "content-disposition") == ["inline"]
      assert get_resp_header(conn, "x-content-type-options") == ["nosniff"]

      assert get_resp_header(conn, "content-security-policy") == [
               "default-src 'none'; style-src 'unsafe-inline'; sandbox"
             ]
    end

    test "serves PDFs inline without sandboxing them", %{conn: conn} do
      attachment = local_attachment("doc-#{System.unique_integer([:positive])}.pdf", "%PDF-1.4")

      conn = get(conn, ~p"/attachments/#{attachment.id}/file")

      assert response(conn, 200) == "%PDF-1.4"
      assert get_resp_header(conn, "content-type") == ["application/pdf"]
      assert get_resp_header(conn, "content-disposition") == ["inline"]
      [csp] = get_resp_header(conn, "content-security-policy")
      refute csp =~ "sandbox"
      assert csp =~ "script-src-attr 'none'"
    end

    test "never renders active document types inline", %{conn: conn} do
      for ext <- ~w(svg html htm xml xhtml js) do
        name = "active-#{System.unique_integer([:positive])}.#{ext}"
        attachment = local_attachment(name, "<script>alert(1)</script>", "image/svg+xml")

        conn = get(conn, ~p"/attachments/#{attachment.id}/file")

        assert response(conn, 200)
        assert get_resp_header(conn, "content-type") == ["application/octet-stream"], ext
        assert get_resp_header(conn, "content-disposition") == ["attachment"], ext

        assert get_resp_header(conn, "content-security-policy") == [
                 "default-src 'none'; style-src 'unsafe-inline'; sandbox"
               ]
      end
    end

    test "redirects s3 attachments to a signed url", %{conn: conn} = context do
      S3UploadConfigHelper.put_s3_upload_config(context, %{
        bucket: "test-bucket",
        region: "eu-west-1",
        access_key_id: "test-access-key",
        secret_access_key: "test-secret-key"
      })

      {:ok, attachment} =
        Attachments.create_attachment(%{
          path: "uploads/remote-file.pdf",
          storage: :s3,
          content_type: "application/pdf"
        })

      conn = get(conn, ~p"/attachments/#{attachment.id}/file")
      redirected = redirected_to(conn, 302)

      assert redirected =~ "http://test-bucket.localhost:9000/uploads/remote-file.pdf?"
      assert redirected =~ "X-Amz-Algorithm="
      assert redirected =~ "X-Amz-Credential="
      assert redirected =~ "X-Amz-Date="
      assert redirected =~ "X-Amz-Expires="
      assert redirected =~ "X-Amz-SignedHeaders="
      assert redirected =~ "X-Amz-Signature="
      assert get_resp_header(conn, "cache-control") == ["private, no-store"]

      query = redirected |> URI.parse() |> Map.fetch!(:query) |> URI.decode_query()
      assert query["response-content-type"] == "application/pdf"
      assert query["response-content-disposition"] == "inline"
    end

    test "makes S3 serve non-allowlisted types as downloads", %{conn: conn} = context do
      S3UploadConfigHelper.put_s3_upload_config(context, %{})

      {:ok, attachment} =
        Attachments.create_attachment(%{
          path: "uploads/remote-file.svg",
          storage: :s3,
          content_type: "image/svg+xml"
        })

      conn = get(conn, ~p"/attachments/#{attachment.id}/file")

      query =
        conn |> redirected_to(302) |> URI.parse() |> Map.fetch!(:query) |> URI.decode_query()

      assert query["response-content-type"] == "application/octet-stream"
      assert query["response-content-disposition"] == "attachment"
    end

    test "serves local thumb variant when requested", %{conn: conn} do
      original_filename = "attachment-original.png"
      thumb_filename = "attachment-original_thumb.png"
      medium_filename = "attachment-original_medium.png"
      uploads_dir = CaseManager.Uploads.local_uploads_dir()
      original_path = Path.join(uploads_dir, original_filename)
      thumb_path = Path.join(uploads_dir, thumb_filename)
      medium_path = Path.join(uploads_dir, medium_filename)

      File.mkdir_p!(uploads_dir)
      File.write!(original_path, "original image")
      File.write!(thumb_path, "thumb image")
      File.write!(medium_path, "medium image")

      on_exit(fn ->
        File.rm(original_path)
        File.rm(thumb_path)
        File.rm(medium_path)
      end)

      {:ok, attachment} =
        Attachments.create_attachment(%{
          path: Path.join("uploads", original_filename),
          variants: %{
            "thumb" => %{
              "path" => Path.join("uploads", thumb_filename),
              "width" => 320,
              "height" => 320
            },
            "medium" => %{
              "path" => Path.join("uploads", medium_filename),
              "width" => 800,
              "height" => 800
            }
          },
          storage: :local,
          content_type: "image/png"
        })

      conn = get(conn, ~p"/attachments/#{attachment.id}/file?variant=thumb")

      assert response(conn, 200) == "thumb image"
      assert get_resp_header(conn, "cache-control") == ["private, no-store"]
    end

    test "serves local medium variant when requested", %{conn: conn} do
      original_filename = "attachment-medium-original.png"
      medium_filename = "attachment-medium-original_medium.png"
      uploads_dir = CaseManager.Uploads.local_uploads_dir()
      original_path = Path.join(uploads_dir, original_filename)
      medium_path = Path.join(uploads_dir, medium_filename)

      File.mkdir_p!(uploads_dir)
      File.write!(original_path, "original image")
      File.write!(medium_path, "medium image")

      on_exit(fn ->
        File.rm(original_path)
        File.rm(medium_path)
      end)

      {:ok, attachment} =
        Attachments.create_attachment(%{
          path: Path.join("uploads", original_filename),
          variants: %{
            "medium" => %{
              "path" => Path.join("uploads", medium_filename),
              "width" => 800,
              "height" => 800
            }
          },
          storage: :local,
          content_type: "image/png"
        })

      conn = get(conn, ~p"/attachments/#{attachment.id}/file?variant=medium")

      assert response(conn, 200) == "medium image"
      assert get_resp_header(conn, "cache-control") == ["private, no-store"]
    end

    test "does not serve unsafe local paths even if a bad row exists", %{conn: conn} do
      attachment =
        Repo.insert!(%Attachment{
          path: "../../etc/passwd",
          storage: :local,
          content_type: "text/plain"
        })

      conn = get(conn, ~p"/attachments/#{attachment.id}/file")

      assert response(conn, 404) == "404"
    end
  end

  defp local_attachment(filename, contents, content_type \\ nil) do
    path = Path.join(CaseManager.Uploads.local_uploads_dir(), filename)
    File.mkdir_p!(CaseManager.Uploads.local_uploads_dir())
    File.write!(path, contents)
    on_exit(fn -> File.rm(path) end)

    {:ok, attachment} =
      Attachments.create_attachment(%{
        path: Path.join("uploads", filename),
        storage: :local,
        content_type: content_type
      })

    attachment
  end
end
