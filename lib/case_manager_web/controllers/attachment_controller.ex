defmodule CaseManagerWeb.AttachmentController do
  use CaseManagerWeb, :controller
  alias CaseManager.Attachments
  alias CaseManager.Uploads

  def file(conn, %{"id" => id} = params) do
    attachment = Attachments.get_attachment!(id)
    variant = requested_variant(params)

    attachment_path =
      attachment
      |> Uploads.variant_path(variant)

    case attachment.storage do
      :s3 ->
        {content_type, disposition} = Uploads.serving_headers(attachment_path)

        {:ok, url} =
          Uploads.presign_get(attachment_path,
            response_content_type: content_type,
            response_content_disposition: disposition
          )

        conn
        |> put_resp_header("cache-control", "private, no-store")
        |> redirect(external: url)

      _storage ->
        send_local_file(conn, attachment_path)
    end
  end

  defp send_local_file(conn, attachment_path) do
    case Uploads.local_attachment_absolute_path(attachment_path) do
      {:ok, path} ->
        if File.exists?(path) do
          {content_type, disposition} = Uploads.serving_headers(path)

          conn
          |> put_resp_header("cache-control", "private, no-store")
          |> put_file_csp(content_type)
          |> put_resp_content_type(content_type, nil)
          |> put_resp_header("content-disposition", disposition)
          |> send_file(200, path)
        else
          send_resp(conn, 404, "404")
        end

      :error ->
        conn
        |> send_resp(404, "404")
        |> halt()
    end
  end

  # Files are served from the app's origin, so lock them down with a CSP that
  # allows no scripts or subresources and sandboxes the document. PDFs keep
  # the app's page CSP instead: Chromium's built-in PDF viewer does not
  # render documents served with `sandbox`, and PDF scripts run inside the
  # viewer rather than on the app's origin.
  defp put_file_csp(conn, "application/pdf"), do: conn

  defp put_file_csp(conn, _content_type) do
    put_resp_header(
      conn,
      "content-security-policy",
      "default-src 'none'; style-src 'unsafe-inline'; sandbox"
    )
  end

  defp requested_variant(%{"variant" => variant}) do
    if Uploads.valid_variant?(variant), do: variant, else: "original"
  end

  defp requested_variant(_params), do: "original"
end
