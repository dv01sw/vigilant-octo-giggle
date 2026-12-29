defmodule CaseManager.UploadsS3IntegrationTest do
  use CaseManager.DataCase, async: false

  alias CaseManager.Attachments
  alias CaseManager.S3UploadConfigHelper
  alias CaseManager.Uploads

  @moduletag :s3_integration
  @moduletag skip:
               System.get_env("S3_URL") in [nil, ""] &&
                 "S3 integration environment is not configured"

  setup context do
    config = s3_test_config()

    S3UploadConfigHelper.put_s3_upload_config(context, s3_upload_config(config))

    wait_until_ready!(config)
    create_bucket!(config)

    {:ok, config: config}
  end

  test "generate_variants_for_attachment uploads image variants with image content type" do
    object_key = "uploads/integration-#{System.unique_integer([:positive])}.png"
    temp_path = Path.join(System.tmp_dir!(), "#{System.unique_integer([:positive])}-s3-image.png")
    image = Vix.Vips.Operation.black!(2000, 2000)
    Image.write!(image, temp_path)
    image_binary = File.read!(temp_path)

    on_exit(fn -> File.rm(temp_path) end)

    assert {:ok, upload_url} = Uploads.presign_put_key(object_key, "image/png")

    assert {:ok, %{status: status}} =
             Req.put(
               url: upload_url,
               body: image_binary,
               headers: [{"content-type", "image/png"}],
               receive_timeout: 15_000
             )

    assert status in 200..299

    assert {:ok, attachment} =
             Attachments.create_attachment(%{
               path: object_key,
               storage: :s3,
               content_type: "image/png"
             })

    assert :ok = Uploads.generate_variants_for_attachment(attachment.id)

    attachment = Attachments.get_attachment!(attachment.id)

    assert attachment.variants["thumb"]["path"]
    assert attachment.variants["medium"]["path"]
    assert attachment.variants["large"]["path"]

    for variant <- ["thumb", "medium", "large"] do
      assert {:ok, url} = Uploads.presign_get(attachment.variants[variant]["path"])

      assert {:ok, %{status: status, headers: headers}} =
               Req.get(url: url, receive_timeout: 15_000)

      assert status == 200

      assert headers
             |> Map.get("content-type", [])
             |> List.first()
             |> String.starts_with?("image/png")
    end
  end

  defp s3_test_config do
    app_config =
      :case_manager
      |> Application.get_env(:s3_upload, [])
      |> Enum.into(%{})

    url =
      System.get_env("S3_URL", "http://localhost:9000/") |> ensure_trailing_slash()

    uri = URI.parse(url)
    bucket = System.get_env("S3_BUCKET") || Map.get(app_config, :bucket, "case-manager")

    addressing_style =
      S3UploadConfigHelper.addressing_style_from_env(
        Map.get(app_config, :addressing_style) || :virtual_host
      )

    %{
      url: url,
      scheme: Map.get(app_config, :scheme, System.get_env("S3_SCHEME") || "http"),
      host: uri.host <> port_suffix(uri.port),
      bucket: bucket,
      addressing_style: addressing_style,
      region: System.get_env("S3_REGION") || Map.get(app_config, :region, "us-east-1"),
      access_key_id:
        System.get_env("S3_ACCESS_KEY_ID") || Map.get(app_config, :access_key_id, "minioadmin"),
      secret_access_key:
        System.get_env("S3_SECRET_ACCESS_KEY") ||
          Map.get(app_config, :secret_access_key, "minioadmin"),
      key_prefix: Map.get(app_config, :key_prefix, "uploads"),
      session_token: Map.get(app_config, :session_token),
      healthcheck_url:
        System.get_env("S3_TEST_HEALTHCHECK_URL") ||
          System.get_env("S3_HEALTHCHECK_URL") ||
          url <> "minio/health/ready"
    }
  end

  defp s3_upload_config(config) do
    %{
      bucket: config.bucket,
      region: config.region,
      access_key_id: config.access_key_id,
      secret_access_key: config.secret_access_key,
      scheme: config.scheme,
      host: config.host,
      addressing_style: config.addressing_style,
      key_prefix: config.key_prefix,
      session_token: config.session_token
    }
  end

  defp wait_until_ready!(config) do
    deadline = System.monotonic_time(:millisecond) + 120_000
    wait_until_ready!(config.healthcheck_url, deadline)
  end

  defp wait_until_ready!(healthcheck_url, deadline) do
    case Req.get(healthcheck_url, receive_timeout: 5_000) do
      {:ok, %{status: 200}} ->
        :ok

      _not_ready ->
        if System.monotonic_time(:millisecond) >= deadline do
          flunk("S3 test service did not become ready at #{healthcheck_url}")
        else
          Process.sleep(1_000)
          wait_until_ready!(healthcheck_url, deadline)
        end
    end
  end

  defp create_bucket!(config) do
    case Req.put(
           url: bucket_url(config),
           body: "",
           receive_timeout: 15_000,
           aws_sigv4: [
             access_key_id: config.access_key_id,
             secret_access_key: config.secret_access_key,
             service: :s3,
             region: config.region,
             token: config.session_token
           ]
         ) do
      {:ok, %{status: status}} when status in [200, 204, 409] ->
        :ok

      {:ok, %{status: status, body: body}} ->
        flunk("Failed to create S3 test bucket: status=#{status} body=#{inspect(body)}")

      {:error, reason} ->
        flunk("Failed to create S3 test bucket: #{inspect(reason)}")
    end
  end

  defp ensure_trailing_slash(url) do
    if String.ends_with?(url, "/"), do: url, else: url <> "/"
  end

  defp bucket_url(config), do: Uploads.s3_url(config)

  defp port_suffix(nil), do: ""
  defp port_suffix(port), do: ":#{port}"
end
