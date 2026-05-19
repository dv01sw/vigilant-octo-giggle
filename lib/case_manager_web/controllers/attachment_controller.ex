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
        {:ok, url} = Uploads.presign_get(attachment_path)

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
          conn
          |> put_resp_header("cache-control", "private, no-store")
          |> put_resp_content_type(MIME.from_path(path))
          |> put_resp_header("content-disposition", "inline")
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

  defp requested_variant(%{"variant" => variant}) do
    if Uploads.valid_variant?(variant), do: variant, else: "original"
  end

  defp requested_variant(_params), do: "original"
end
