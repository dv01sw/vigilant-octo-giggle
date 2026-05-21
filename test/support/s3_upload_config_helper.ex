defmodule CaseManager.S3UploadConfigHelper do
  @moduledoc false

  def put_s3_upload_config(context, overrides \\ %{}) do
    original_config = Application.get_env(:case_manager, :s3_upload)
    config = Map.merge(default_s3_upload_config(), Map.new(overrides))

    Application.put_env(:case_manager, :s3_upload, config)

    ExUnit.Callbacks.on_exit(context, fn ->
      if is_nil(original_config) do
        Application.delete_env(:case_manager, :s3_upload)
      else
        Application.put_env(:case_manager, :s3_upload, original_config)
      end
    end)

    config
  end

  def default_s3_upload_config do
    bucket = System.get_env("S3_BUCKET") || "case-manager"

    %{
      bucket: bucket,
      region: System.get_env("S3_REGION") || "us-east-1",
      access_key_id: System.get_env("S3_ACCESS_KEY_ID") || "minioadmin",
      secret_access_key: System.get_env("S3_SECRET_ACCESS_KEY") || "minioadmin",
      host: s3_host(),
      addressing_style: addressing_style_from_env(),
      scheme: System.get_env("S3_SCHEME") || "http",
      key_prefix: System.get_env("S3_KEY_PREFIX") || "uploads"
    }
  end

  def addressing_style_from_env(default \\ :virtual_host) do
    case System.get_env("S3_ADDRESSING_STYLE") do
      nil -> default
      "" -> default
      "virtual_host" -> :virtual_host
      "path" -> :path
      style -> raise ArgumentError, "invalid S3_ADDRESSING_STYLE: #{inspect(style)}"
    end
  end

  defp s3_host do
    case System.get_env("S3_URL") do
      nil ->
        System.get_env("S3_HOST") || "localhost:9000"

      "" ->
        System.get_env("S3_HOST") || "localhost:9000"

      url ->
        uri = URI.parse(url)
        uri.host <> if(uri.port, do: ":#{uri.port}", else: "")
    end
  end
end
