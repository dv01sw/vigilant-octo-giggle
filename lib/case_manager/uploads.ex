defmodule CaseManager.Uploads do
  @moduledoc false

  alias CaseManager.Attachments.Attachment
  alias CaseManager.Repo

  require Logger

  @default_prefix "uploads"
  @default_signed_url_ttl 900
  @service "s3"
  @thumb_size 320
  @medium_size 800
  @large_size 1600
  @resizable_extensions ~w(.jpg .jpeg .png .webp)
  @resizable_content_types ~w(image/jpeg image/png image/webp)
  # Types that are safe to render inline on the app's origin. Anything else
  # (e.g. SVG, HTML, XML) could run scripts and is sent as a download.
  @inline_content_types ~w(image/jpeg image/png image/webp application/pdf)
  @variant_names ~w(original thumb medium large)
  @variants %{
    "thumb" => @thumb_size,
    "medium" => @medium_size,
    "large" => @large_size
  }
  @attachment_attr_keys ~w(path original_filename storage content_type width height variants)a
  @attachment_attr_key_map Map.new(@attachment_attr_keys, &{Atom.to_string(&1), &1})
  @variant_metadata_keys ~w(content_type width height variants)a
  @variant_generation_topic "uploads"

  def storage do
    if s3_enabled?(), do: :s3, else: :local
  end

  def s3_enabled? do
    s3_config() != %{}
  end

  def s3_config do
    :case_manager
    |> Application.get_env(:s3_upload, %{})
    |> Enum.into(%{})
  end

  def subscribe do
    Phoenix.PubSub.subscribe(CaseManager.PubSub, @variant_generation_topic)
  end

  def ensure_local_uploads_dir! do
    local_uploads_dir()
    |> File.mkdir_p!()
  end

  def local_uploads_dir do
    Application.fetch_env!(:case_manager, :local_uploads_dir)
  end

  def local_attachment_absolute_path!(path) do
    case local_attachment_absolute_path(path) do
      {:ok, absolute_path} -> absolute_path
      :error -> raise ArgumentError, "unsafe local attachment path"
    end
  end

  def local_attachment_absolute_path(path) do
    with {:ok, relative_path} <- normalize_local_attachment_relative_path(path) do
      uploads_dir = Path.expand(local_uploads_dir())
      absolute_path = Path.expand(relative_path, uploads_dir)

      if String.starts_with?(absolute_path, uploads_dir <> "/") or absolute_path == uploads_dir do
        {:ok, absolute_path}
      else
        :error
      end
    end
  end

  @doc """
  Presigns a browser upload for a LiveView upload entry.

  The `content-type` header is part of the signature, fixed to the type
  derived from the object key's extension, so the holder of the URL cannot
  store the object with another type. The returned `:headers` must be sent
  with the PUT (the S3 uploader in `assets/js/uploaders.js` does that).
  """
  def presign_put(entry) do
    key = object_key(entry)
    content_type = MIME.from_path(key)

    {:ok,
     %{
       key: key,
       method: "PUT",
       url: signed_url("PUT", key, content_type: content_type),
       headers: %{"content-type" => content_type}
     }}
  end

  @doc """
  Presigns a download. Pass `:response_content_type` and/or
  `:response_content_disposition` to make S3 serve the object with those
  headers, whatever metadata was stored with it.
  """
  def presign_get(key, opts \\ []) do
    query =
      %{
        "response-content-type" => Keyword.get(opts, :response_content_type),
        "response-content-disposition" => Keyword.get(opts, :response_content_disposition)
      }
      |> Map.reject(fn {_name, value} -> is_nil(value) end)

    {:ok, signed_url("GET", key, query: query)}
  end

  @doc """
  Presigns a server-side upload whose `content-type` header is part of the
  signature.
  """
  def presign_put_key(key, content_type) when is_binary(content_type) do
    {:ok, signed_url("PUT", key, content_type: content_type)}
  end

  def csp_origins do
    if s3_enabled?() do
      [origin()]
    else
      []
    end
  end

  def s3_url(config, key \\ "") do
    scheme = Map.get(config, :scheme, "https")
    "#{scheme}://#{host(config)}#{canonical_uri(config, key)}"
  end

  def s3_addressing_style(config) do
    case Map.get(config, :addressing_style, :virtual_host) do
      nil -> :virtual_host
      :virtual_host -> :virtual_host
      :path -> :path
      style -> raise ArgumentError, "invalid s3_upload addressing_style: #{inspect(style)}"
    end
  end

  def prepare_attachment_attrs(attrs) do
    attrs = normalize_keys(attrs)
    path = attachment_path(attrs)

    attrs
    |> Map.put(:content_type, Map.get(attrs, :content_type) || MIME.from_path(path))
    |> Map.put_new(:variants, %{})
  end

  defp broadcast_variant_generation([]), do: :ok

  defp broadcast_variant_generation(attachment_ids) do
    Phoenix.PubSub.broadcast(
      CaseManager.PubSub,
      @variant_generation_topic,
      {:generate_attachment_variants, attachment_ids}
    )
  end

  def request_variant_generation(attachments) when is_list(attachments) do
    attachments
    |> attachments_requiring_variant_generation()
    |> broadcast_variant_generation()
  end

  def request_variant_generation(%Attachment{} = attachment) do
    request_variant_generation([attachment])
  end

  def generate_variants_for_attachment(%Attachment{} = attachment) do
    if variant_generation_needed?(attachment) do
      attachment
      |> attachment_attrs()
      |> process_resizable_image()
      |> persist_variant_metadata(attachment)
    else
      :ok
    end
  end

  def generate_variants_for_attachment(attachment_id) do
    case Repo.get(Attachment, attachment_id) do
      %Attachment{} = attachment -> generate_variants_for_attachment(attachment)
      nil -> :ok
    end
  end

  def variant_path(%Attachment{} = attachment, "original"), do: attachment.path

  def variant_path(%Attachment{} = attachment, variant) when variant in @variant_names do
    variant_file_data(attachment, variant)["path"] || attachment.path
  end

  def image_attachment?(%Attachment{} = attachment) do
    image_content_type?(attachment.content_type)
  end

  def image_attachment?(attachment) when is_map(attachment) do
    attachment
    |> Map.get(:content_type, MIME.from_path(Map.get(attachment, :path, "")))
    |> image_content_type?()
  end

  def valid_variant?(variant), do: variant in @variant_names

  @doc """
  Returns the `{content_type, content_disposition}` to serve a stored file
  with. The type is derived from the stored path's extension (never from
  client-supplied metadata). Only types in the inline allowlist are served
  inline; everything else becomes an `application/octet-stream` download.
  """
  def serving_headers(path) when is_binary(path) do
    content_type = MIME.from_path(path)

    if content_type in @inline_content_types do
      {content_type, "inline"}
    else
      {"application/octet-stream", "attachment"}
    end
  end

  def normalize_local_attachment_path(path) do
    normalize_local_attachment_relative_path(path)
    |> local_attachment_public_path()
  end

  defp object_key(entry) do
    prefix = Map.get(s3_config(), :key_prefix, @default_prefix)
    ext = Path.extname(entry.client_name || "")
    Path.join(prefix, "#{entry.uuid}#{ext}")
  end

  defp process_resizable_image(attrs) do
    with {:ok, original_binary} <- fetch_original_binary(attrs),
         {:ok, image} <- safe_image_from_binary(original_binary),
         {:ok, image} <- safe_image_autorotate(image),
         attrs <- build_variant_attrs(attrs, image) do
      {:ok, attrs}
    else
      {:error, reason} ->
        Logger.warning(
          "Attachment #{Map.get(attrs, :storage)} variant generation failed: #{inspect(reason)} for #{attachment_path(attrs)}"
        )

        {:ok, attrs}
    end
  end

  defp fetch_original_binary(%{storage: :local, path: path}) do
    path
    |> local_attachment_absolute_path!()
    |> File.read()
  end

  defp fetch_original_binary(%{storage: :s3, path: path}) do
    with {:ok, url} <- presign_get(path),
         {:ok, %{status: 200, body: body}} <- Req.get(url: url) do
      {:ok, body}
    else
      {:ok, %{status: status}} -> {:error, {:s3_download_failed, status}}
      {:error, reason} -> {:error, reason}
    end
  end

  defp build_variant_attrs(attrs, image) do
    width = Vix.Vips.Image.width(image)
    height = Vix.Vips.Image.height(image)

    attrs =
      attrs
      |> Map.put(:width, width)
      |> Map.put(:height, height)

    Enum.reduce(@variants, attrs, fn {variant, max_size}, acc ->
      generate_variant(acc, image, width, height, variant, max_size)
    end)
  end

  defp generate_variant(attrs, _image, width, height, variant, max_size)
       when max(width, height) <= max_size do
    put_variant_data(
      attrs,
      variant,
      %{
        "path" => nil,
        "width" => width,
        "height" => height
      }
    )
  end

  defp generate_variant(attrs, image, _width, _height, variant, max_size) do
    with {:ok, resized} <-
           Image.thumbnail(image, max_size, fit: :contain, crop: :none, autorotate: false),
         variant_path <- variant_file_path(Map.fetch!(attrs, :path), variant),
         :ok <- persist_variant(attrs, variant_path, resized),
         variant_width <- Vix.Vips.Image.width(resized),
         variant_height <- Vix.Vips.Image.height(resized) do
      put_variant_data(attrs, variant, %{
        "path" => variant_path,
        "width" => variant_width,
        "height" => variant_height
      })
    else
      {:error, _reason} -> attrs
    end
  end

  defp persist_variant(%{storage: :local, content_type: content_type}, variant_path, image) do
    absolute_path = local_attachment_absolute_path!(variant_path)
    File.mkdir_p!(Path.dirname(absolute_path))

    case safe_image_write(image, absolute_path, write_options(content_type)) do
      {:ok, _image} -> :ok
      {:error, reason} -> {:error, reason}
    end
  end

  defp persist_variant(%{storage: :s3, content_type: content_type}, variant_path, image) do
    temp_path = temp_variant_path(variant_path)

    result =
      with {:ok, _image} <- safe_image_write(image, temp_path, write_options(content_type)),
           {:ok, binary} <- File.read(temp_path),
           {:ok, url} <- presign_put_key(variant_path, content_type),
           {:ok, %{status: status}} <-
             Req.put(
               url: url,
               body: binary,
               headers: [{"content-type", content_type}]
             ),
           true <- status in 200..299 do
        :ok
      else
        false -> {:error, :s3_upload_failed}
        {:error, reason} -> {:error, reason}
      end

    File.rm(temp_path)
    result
  end

  defp put_variant_data(attrs, variant, variant_data) do
    Map.update(attrs, :variants, %{variant => variant_data}, fn variants ->
      Map.put(variants || %{}, variant, variant_data)
    end)
  end

  defp variant_file_path(path, variant) do
    ext = Path.extname(path)
    base = Path.rootname(path, ext)
    "#{base}_#{variant}#{ext}"
  end

  defp write_options("image/jpeg"), do: [quality: 85]
  defp write_options("image/png"), do: [compression: 6]
  defp write_options("image/webp"), do: [quality: 85]
  defp write_options(_content_type), do: []

  defp resizable_image?(attrs) do
    content_type = Map.get(attrs, :content_type)
    ext = attrs |> attachment_path() |> Path.extname() |> String.downcase()
    content_type in @resizable_content_types and ext in @resizable_extensions
  end

  defp normalize_keys(attrs) do
    Enum.into(attrs, %{}, fn
      {key, value} when is_binary(key) -> {Map.get(@attachment_attr_key_map, key, key), value}
      pair -> pair
    end)
  end

  defp attachment_attrs(%Attachment{} = attachment) do
    attachment
    |> Map.take(@attachment_attr_keys)
    |> Map.update(:variants, %{}, &(&1 || %{}))
  end

  defp variant_generation_needed?(attachment) do
    attachment
    |> attachment_attrs()
    |> resizable_image?() and not variant_metadata_complete?(attachment)
  end

  defp attachments_requiring_variant_generation(attachments) do
    attachments
    |> Enum.filter(&variant_generation_needed?/1)
    |> Enum.map(& &1.id)
    |> Enum.reject(&is_nil/1)
  end

  defp variant_metadata_complete?(%Attachment{} = attachment) do
    present?(attachment.width) and
      present?(attachment.height) and
      Enum.all?(Map.keys(@variants), &variant_dimensions_present?(attachment, &1))
  end

  defp variant_dimensions_present?(attachment, variant) when is_binary(variant) do
    variant_data = variant_file_data(attachment, variant)
    present?(variant_data["width"]) and present?(variant_data["height"])
  end

  defp persist_variant_metadata({:ok, attrs}, %Attachment{} = attachment) do
    attachment
    |> Attachment.changeset(Map.take(attrs, @variant_metadata_keys))
    |> Repo.update()
    |> case do
      {:ok, _attachment} ->
        :ok

      {:error, changeset} ->
        Logger.warning(
          "Persisting attachment #{attachment.id} variant metadata failed: #{inspect(changeset.errors)} for #{attachment.path}"
        )

        :ok
    end
  end

  defp temp_variant_path(variant_path) do
    ext = Path.extname(variant_path)
    base = Path.rootname(Path.basename(variant_path), ext)
    Path.join(System.tmp_dir!(), "#{base}-#{System.unique_integer([:positive])}#{ext}")
  end

  defp safe_image_write(image, path, options) do
    normalize_result(fn -> Image.write(image, path, options) end)
  end

  defp safe_image_from_binary(binary) do
    normalize_result(fn -> Image.from_binary(binary) end)
  end

  defp safe_image_autorotate(image) do
    normalize_result(fn -> Image.autorotate(image) end)
    |> case do
      {:ok, {rotated, _flags}} -> {:ok, rotated}
      {:error, reason} -> {:error, reason}
    end
  end

  defp normalize_result(fun) do
    fun.()
  rescue
    error -> {:error, error}
  catch
    kind, reason -> {:error, {kind, reason}}
  end

  defp variant_file_data(%Attachment{} = attachment, variant) do
    variant_file_data(attachment_attrs(attachment), variant)
  end

  defp variant_file_data(attrs, variant) when is_map(attrs) and is_binary(variant) do
    attrs
    |> Map.get(:variants, %{})
    |> Map.get(variant, %{})
  end

  defp attachment_path(attrs) when is_map(attrs) do
    Map.get(attrs, :path) || ""
  end

  defp local_attachment_public_path({:ok, relative_path}),
    do: {:ok, Path.join("uploads", relative_path)}

  defp local_attachment_public_path(:error), do: :error

  defp image_content_type?(content_type) do
    content_type
    |> to_string()
    |> String.starts_with?("image/")
  end

  defp normalize_local_attachment_relative_path(path) when is_binary(path) do
    trimmed_path = String.trim(path)

    cond do
      trimmed_path == "" ->
        :error

      Path.type(trimmed_path) == :absolute ->
        :error

      true ->
        relative_path =
          case String.trim_leading(trimmed_path, "/") do
            "uploads/" <> rest -> rest
            other -> other
          end

        normalized_path = Path.relative(relative_path)

        # Path.relative/1 does not collapse "..", so reject the segment anywhere.
        if normalized_path in [".", ""] or ".." in Path.split(normalized_path) do
          :error
        else
          {:ok, normalized_path}
        end
    end
  end

  defp normalize_local_attachment_relative_path(_path), do: :error

  defp signed_url(method, key, opts) do
    config = s3_config()
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    amz_date = Calendar.strftime(now, "%Y%m%dT%H%M%SZ")
    date_stamp = Calendar.strftime(now, "%Y%m%d")
    scope = "#{date_stamp}/#{config.region}/#{@service}/aws4_request"
    host = host(config)
    uri = canonical_uri(config, key)
    signed_headers = signed_headers(host, Keyword.get(opts, :content_type))
    signed_header_names = Enum.map_join(signed_headers, ";", &elem(&1, 0))

    query_params =
      opts
      |> Keyword.get(:query, %{})
      |> Map.merge(%{
        "X-Amz-Algorithm" => "AWS4-HMAC-SHA256",
        "X-Amz-Credential" => "#{config.access_key_id}/#{scope}",
        "X-Amz-Date" => amz_date,
        "X-Amz-Expires" =>
          Integer.to_string(Map.get(config, :signed_url_ttl_seconds, @default_signed_url_ttl)),
        "X-Amz-SignedHeaders" => signed_header_names
      })
      |> maybe_put_security_token(config)

    canonical_query = canonical_query(query_params)

    canonical_request =
      [
        method,
        uri,
        canonical_query,
        Enum.map_join(signed_headers, "", fn {name, value} -> "#{name}:#{value}\n" end),
        signed_header_names,
        "UNSIGNED-PAYLOAD"
      ]
      |> Enum.join("\n")

    string_to_sign =
      [
        "AWS4-HMAC-SHA256",
        amz_date,
        scope,
        sha256_hex(canonical_request)
      ]
      |> Enum.join("\n")

    signature =
      config.secret_access_key
      |> signing_key(date_stamp, config.region, @service)
      |> hmac_sha256(string_to_sign)
      |> Base.encode16(case: :lower)

    "#{s3_url(config, key)}?#{canonical_query}&X-Amz-Signature=#{signature}"
  end

  # Canonical headers must be lowercase and sorted by name.
  defp signed_headers(host, nil), do: [{"host", host}]

  defp signed_headers(host, content_type),
    do: [{"content-type", String.trim(content_type)}, {"host", host}]

  defp origin do
    config = s3_config()
    scheme = Map.get(config, :scheme, "https")
    endpoint = endpoint(config)
    "#{scheme}://#{endpoint.host}"
  end

  defp host(config) do
    endpoint(config).host
  end

  defp canonical_uri(config, key) do
    segments = [endpoint(config).path_prefix | String.split(key, "/", trim: true)]
    "/" <> Enum.map_join(Enum.reject(segments, &is_nil/1), "/", &uri_encode/1)
  end

  defp endpoint(config) do
    case s3_addressing_style(config) do
      :virtual_host ->
        %{
          host: virtual_host(config),
          path_prefix: nil
        }

      :path ->
        %{
          host: path_style_host(config),
          path_prefix: config.bucket
        }
    end
  end

  defp virtual_host(config) do
    case Map.get(config, :host) do
      nil -> "#{config.bucket}.s3.#{config.region}.amazonaws.com"
      "" -> "#{config.bucket}.s3.#{config.region}.amazonaws.com"
      host -> virtual_host(config, host)
    end
  end

  defp path_style_host(config) do
    case Map.get(config, :host) do
      nil -> "s3.#{config.region}.amazonaws.com"
      "" -> "s3.#{config.region}.amazonaws.com"
      host -> host
    end
  end

  defp virtual_host(config, host) do
    if String.starts_with?(host, "#{config.bucket}.") do
      host
    else
      "#{config.bucket}.#{host}"
    end
  end

  defp canonical_query(params) do
    params
    |> Enum.sort_by(fn {key, _value} -> key end)
    |> Enum.map_join("&", fn {key, value} -> "#{uri_encode(key)}=#{uri_encode(value)}" end)
  end

  defp maybe_put_security_token(query_params, config) do
    case Map.get(config, :session_token) do
      nil -> query_params
      "" -> query_params
      token -> Map.put(query_params, "X-Amz-Security-Token", token)
    end
  end

  defp signing_key(secret_access_key, date_stamp, region, service) do
    ("AWS4" <> secret_access_key)
    |> hmac_sha256(date_stamp)
    |> hmac_sha256(region)
    |> hmac_sha256(service)
    |> hmac_sha256("aws4_request")
  end

  defp sha256_hex(data) do
    :sha256
    |> :crypto.hash(data)
    |> Base.encode16(case: :lower)
  end

  defp hmac_sha256(key, data) do
    :crypto.mac(:hmac, :sha256, key, data)
  end

  defp uri_encode(value) do
    value
    |> to_string()
    |> URI.encode(&URI.char_unreserved?/1)
  end

  defp present?(value), do: value not in [nil, ""]
end
