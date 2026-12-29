defmodule CaseManager.UploadsTest do
  use CaseManager.DataCase

  alias CaseManager.Attachments
  alias CaseManager.Uploads

  @png_base64 "iVBORw0KGgoAAAANSUhEUgAAAAIAAAACCAIAAAD91JpzAAAAFElEQVR4nGP8z8DAwMDAxMDAwMAAAAcAAgMBApVjAAAAAElFTkSuQmCC"

  setup do
    original_config = Application.get_env(:case_manager, :s3_upload)

    on_exit(fn ->
      if is_nil(original_config) do
        Application.delete_env(:case_manager, :s3_upload)
      else
        Application.put_env(:case_manager, :s3_upload, original_config)
      end
    end)

    :ok
  end

  test "prepare_attachment_attrs normalizes image uploads without generating variants" do
    uploads_dir = Uploads.local_uploads_dir()
    File.mkdir_p!(uploads_dir)
    original_relative_path = Path.join("uploads", "variant-test.png")
    original_absolute_path = Path.join(uploads_dir, "variant-test.png")
    File.write!(original_absolute_path, Base.decode64!(String.trim(@png_base64)))

    on_exit(fn ->
      File.rm(original_absolute_path)
      File.rm(Uploads.local_attachment_absolute_path!("uploads/variant-test_thumb.png"))
      File.rm(Uploads.local_attachment_absolute_path!("uploads/variant-test_medium.png"))
      File.rm(Uploads.local_attachment_absolute_path!("uploads/variant-test_large.png"))
    end)

    attrs =
      Uploads.prepare_attachment_attrs(%{
        path: original_relative_path,
        storage: :local,
        content_type: "image/png"
      })

    assert attrs.content_type == "image/png"
    assert Map.get(attrs, :width) == nil
    assert Map.get(attrs, :height) == nil
    assert Map.get(attrs, :variants) == %{}
  end

  test "non-image attachments keep only original metadata" do
    attrs =
      Uploads.prepare_attachment_attrs(%{
        path: "uploads/file.pdf",
        storage: :local,
        content_type: "application/pdf"
      })

    assert Map.get(attrs, :variants) == %{}
    assert Map.get(attrs, :width) == nil
    assert Map.get(attrs, :height) == nil
  end

  test "generate_variants_for_attachment persists image metadata fields" do
    uploads_dir = Uploads.local_uploads_dir()
    File.mkdir_p!(uploads_dir)
    original_relative_path = Path.join("uploads", "persist-test.png")
    original_absolute_path = Path.join(uploads_dir, "persist-test.png")
    File.write!(original_absolute_path, Base.decode64!(String.trim(@png_base64)))

    on_exit(fn ->
      File.rm(original_absolute_path)
      File.rm(Uploads.local_attachment_absolute_path!("uploads/persist-test_thumb.png"))
      File.rm(Uploads.local_attachment_absolute_path!("uploads/persist-test_medium.png"))
      File.rm(Uploads.local_attachment_absolute_path!("uploads/persist-test_large.png"))
    end)

    assert {:ok, attachment} =
             Attachments.create_attachment(%{
               path: original_relative_path,
               storage: :local,
               content_type: "image/png"
             })

    assert attachment.width == nil
    assert attachment.height == nil
    assert attachment.content_type == "image/png"

    assert :ok = Uploads.generate_variants_for_attachment(attachment.id)

    attachment = Attachments.get_attachment!(attachment.id)

    assert attachment.width == 2
    assert attachment.height == 2
    assert attachment.variants["thumb"]["path"] == nil
    assert attachment.variants["thumb"]["width"] == 2
    assert attachment.variants["thumb"]["height"] == 2
    assert attachment.variants["medium"]["width"] == 2
    assert attachment.variants["large"]["width"] == 2
  end

  test "configured upload service generates variants from upload events" do
    refute Process.whereis(CaseManager.AttachmentVariantGenerator)
    generator = start_supervised!(CaseManager.AttachmentVariantGenerator)

    uploads_dir = Uploads.local_uploads_dir()
    File.mkdir_p!(uploads_dir)
    filename = "generator-test-#{System.unique_integer([:positive])}.png"
    relative_path = Path.join("uploads", filename)
    absolute_path = Path.join(uploads_dir, filename)
    File.write!(absolute_path, Base.decode64!(String.trim(@png_base64)))

    on_exit(fn -> File.rm(absolute_path) end)

    assert {:ok, attachment} =
             Attachments.create_attachment(%{
               path: relative_path,
               storage: :local,
               content_type: "image/png"
             })

    assert :ok = Uploads.request_variant_generation(attachment)
    :sys.get_state(generator)

    attachment = Attachments.get_attachment!(attachment.id)
    assert attachment.width == 2
    assert attachment.height == 2
    assert attachment.variants["thumb"]["width"] == 2
  end

  test "presign_get fails hard with partial s3 config" do
    Application.put_env(:case_manager, :s3_upload, %{bucket: "test-bucket"})

    assert_raise KeyError, fn ->
      Uploads.presign_get("uploads/file.pdf")
    end
  end

  test "signed upload and download URLs expire after 15 minutes by default" do
    Application.put_env(
      :case_manager,
      :s3_upload,
      CaseManager.S3UploadConfigHelper.default_s3_upload_config()
    )

    assert {:ok, get_url} = Uploads.presign_get("uploads/file.pdf")
    assert {:ok, put_url} = Uploads.presign_put_key("uploads/file.pdf", "application/pdf")

    for url <- [get_url, put_url] do
      expires = url |> URI.parse() |> Map.fetch!(:query) |> URI.decode_query()
      assert expires["X-Amz-Expires"] == "900"
    end
  end

  test "normalize_local_attachment_path rejects traversal paths" do
    assert Uploads.normalize_local_attachment_path("../../etc/passwd") == :error
    assert Uploads.normalize_local_attachment_path("/etc/passwd") == :error
    assert Uploads.normalize_local_attachment_path("uploads/../secret.txt") == :error
  end

  test "normalize_local_attachment_path rejects '..' segments anywhere in the path" do
    for path <- [
          "a/../../etc/passwd",
          "uploads/x/../../../etc/passwd",
          "./../etc",
          "a/b/..",
          "..",
          "a/../b.png"
        ] do
      assert Uploads.normalize_local_attachment_path(path) == :error, "accepted #{path}"
      assert Uploads.local_attachment_absolute_path(path) == :error, "resolved #{path}"
    end
  end

  test "normalize_local_attachment_path keeps names that only contain dots" do
    assert Uploads.normalize_local_attachment_path("uploads/a..b.png") ==
             {:ok, "uploads/a..b.png"}
  end

  test "keeps the original path and recognizes only supported variant names" do
    alias CaseManager.Attachments.Attachment

    attachment = %Attachment{path: "uploads/example.png"}
    assert Uploads.variant_path(attachment, "original") == attachment.path
    assert Uploads.valid_variant?("original")
    refute Uploads.valid_variant?("unknown")
  end

  test "identifies image MIME types independently of the name" do
    assert Uploads.image_attachment?(%{content_type: "image/png", path: "uploads/photo"})
    refute Uploads.image_attachment?(%{content_type: "text/plain", path: "uploads/photo.png"})
    refute Uploads.image_attachment?(%{content_type: nil})
  end

  test "local attachment lookup accepts a relative upload path" do
    assert {:ok, absolute} = Uploads.local_attachment_absolute_path("uploads/example.png")
    assert absolute == Path.join(Uploads.local_uploads_dir(), "example.png")
    assert Uploads.local_attachment_absolute_path!("uploads/example.png") == absolute
  end

  test "builds path-style and virtual-host object URLs and CSP origins" do
    config = %{
      host: "objects.example.org",
      bucket: "attachments",
      scheme: "https",
      addressing_style: :path
    }

    assert Uploads.s3_url(config, "uploads/report.pdf") ==
             "https://objects.example.org/attachments/uploads/report.pdf"

    virtual = %{config | addressing_style: :virtual_host}

    assert Uploads.s3_url(virtual, "uploads/report.pdf") ==
             "https://attachments.objects.example.org/uploads/report.pdf"

    Application.put_env(:case_manager, :s3_upload, virtual)
    assert "https://attachments.objects.example.org" in Uploads.csp_origins()
  end

  test "uses local storage when S3 is disabled and creates the upload directory" do
    Application.delete_env(:case_manager, :s3_upload)
    assert Uploads.storage() == :local
    refute Uploads.s3_enabled?()
    Uploads.ensure_local_uploads_dir!()
    assert File.dir?(Uploads.local_uploads_dir())
    assert Uploads.local_attachment_absolute_path(nil) == :error
    assert_raise ArgumentError, fn -> Uploads.local_attachment_absolute_path!(nil) end
  end

  test "presigns a new upload using its client filename and the configured key prefix", context do
    CaseManager.S3UploadConfigHelper.put_s3_upload_config(context, %{
      host: "objects.example.org",
      bucket: "attachments",
      key_prefix: "incoming",
      scheme: "https",
      addressing_style: :path
    })

    assert {:ok, %{key: key, url: url}} =
             Uploads.presign_put(%{uuid: "new-upload", client_name: "report.pdf"})

    assert key == "incoming/new-upload.pdf"
    assert URI.parse(url).path == "/attachments/incoming/new-upload.pdf"
  end

  test "presigned uploads sign the content type derived from the extension", context do
    CaseManager.S3UploadConfigHelper.put_s3_upload_config(context, %{})

    assert {:ok, %{url: url, headers: headers}} =
             Uploads.presign_put(%{uuid: "typed", client_name: "Photo.JPG"})

    assert headers == %{"content-type" => "image/jpeg"}
    assert query(url)["X-Amz-SignedHeaders"] == "content-type;host"

    assert {:ok, variant_url} = Uploads.presign_put_key("uploads/v.png", "image/png")
    assert query(variant_url)["X-Amz-SignedHeaders"] == "content-type;host"
  end

  test "presigned downloads can override the response headers", context do
    CaseManager.S3UploadConfigHelper.put_s3_upload_config(context, %{})

    assert {:ok, plain} = Uploads.presign_get("uploads/file.svg")
    refute Map.has_key?(query(plain), "response-content-type")
    assert query(plain)["X-Amz-SignedHeaders"] == "host"

    assert {:ok, url} =
             Uploads.presign_get("uploads/file.svg",
               response_content_type: "application/octet-stream",
               response_content_disposition: "attachment"
             )

    assert query(url)["response-content-type"] == "application/octet-stream"
    assert query(url)["response-content-disposition"] == "attachment"
  end

  test "serving_headers only allows inline rendering for safe types" do
    assert Uploads.serving_headers("uploads/a.png") == {"image/png", "inline"}
    assert Uploads.serving_headers("uploads/a.JPEG") == {"image/jpeg", "inline"}
    assert Uploads.serving_headers("uploads/a.webp") == {"image/webp", "inline"}
    assert Uploads.serving_headers("uploads/a.pdf") == {"application/pdf", "inline"}

    for path <- ~w(uploads/a.svg uploads/a.html uploads/a.js uploads/a.xml uploads/a) do
      assert Uploads.serving_headers(path) == {"application/octet-stream", "attachment"}
    end
  end

  test "S3 missing objects leave attachment dimensions and variants empty", context do
    server =
      start_supervised!(
        {Bandit, plug: {__MODULE__, {self(), :missing}}, port: 0, ip: {127, 0, 0, 1}}
      )

    assert {:ok, {_, port}} = ThousandIsland.listener_info(server)

    CaseManager.S3UploadConfigHelper.put_s3_upload_config(context, %{
      bucket: "test-uploads",
      host: "127.0.0.1:#{port}",
      scheme: "http",
      addressing_style: :path
    })

    assert {:ok, attachment} =
             Attachments.create_attachment(%{
               path: "uploads/missing.png",
               storage: :s3,
               content_type: "image/png"
             })

    assert :ok = Uploads.generate_variants_for_attachment(attachment.id)
    persisted = Attachments.get_attachment!(attachment.id)
    assert persisted.width == nil
    assert persisted.height == nil
    assert persisted.variants == %{}
    refute_received {:s3_put, _, _, _}
  end

  test "persists a resized local JPEG and keeps the original as the large fallback" do
    Uploads.ensure_local_uploads_dir!()
    key = "uploads/resize-#{System.unique_integer([:positive])}.jpg"
    original = Uploads.local_attachment_absolute_path!(key)

    on_exit(fn ->
      for path <- [original | Path.wildcard(Path.rootname(original) <> "_*.jpg")],
          do: File.rm(path)
    end)

    Vix.Vips.Operation.black!(1_000, 500) |> Image.write!(original)

    assert {:ok, attachment} =
             Attachments.create_attachment(%{
               path: key,
               storage: :local,
               content_type: "image/jpeg"
             })

    assert :ok = Uploads.generate_variants_for_attachment(attachment.id)
    persisted = Attachments.get_attachment!(attachment.id)
    assert %{"path" => thumb, "width" => width, "height" => height} = persisted.variants["thumb"]
    assert {:ok, image} = Image.open(Uploads.local_attachment_absolute_path!(thumb))
    assert Image.width(image) == width
    assert Image.height(image) == height
    assert width < 1_000
    assert Uploads.variant_path(persisted, "large") == key
  end

  test "stores resized S3 variants with their image MIME type and dimensions", context do
    png = Vix.Vips.Operation.black!(1_600, 800) |> Image.write!(:memory, suffix: ".png")
    key = "uploads/large.png"

    server =
      start_supervised!({Bandit, plug: {__MODULE__, {self(), png}}, port: 0, ip: {127, 0, 0, 1}})

    assert {:ok, {_, port}} = ThousandIsland.listener_info(server)

    CaseManager.S3UploadConfigHelper.put_s3_upload_config(context, %{
      bucket: "test-uploads",
      host: "127.0.0.1:#{port}",
      scheme: "http",
      addressing_style: :path
    })

    assert {:ok, attachment} =
             Attachments.create_attachment(%{path: key, storage: :s3, content_type: "image/png"})

    assert :ok = Uploads.generate_variants_for_attachment(attachment.id)
    persisted = Attachments.get_attachment!(attachment.id)
    assert {persisted.width, persisted.height} == {1_600, 800}
    assert_receive {:s3_get, "/test-uploads/" <> ^key}

    for variant <- ["thumb", "medium"] do
      assert %{"path" => path, "width" => width, "height" => height} = persisted.variants[variant]
      assert width < persisted.width
      assert width == height * 2
      request_path = "/test-uploads/" <> path
      assert_receive {:s3_put, ^request_path, "image/png", body}
      assert {:ok, resized} = Image.from_binary(body)
      assert Image.width(resized) == width
      assert Image.height(resized) == height
      assert Uploads.variant_path(persisted, variant) == path
    end

    assert :ok = Uploads.generate_variants_for_attachment(persisted.id)
    refute_receive {:s3_get, _path}

    assert :ok = Uploads.generate_variants_for_attachment(-1)
  end

  test "rejects a failed S3 variant write and retains the original", context do
    image = Vix.Vips.Operation.black!(1_000, 500) |> Image.write!(:memory, suffix: ".webp")
    key = "uploads/resizable.webp"

    server =
      start_supervised!(
        {Bandit, plug: {__MODULE__, {self(), image, 403}}, port: 0, ip: {127, 0, 0, 1}}
      )

    assert {:ok, {_, port}} = ThousandIsland.listener_info(server)

    CaseManager.S3UploadConfigHelper.put_s3_upload_config(context, %{
      bucket: "test-uploads",
      host: "127.0.0.1:#{port}",
      scheme: "http",
      addressing_style: :path
    })

    assert {:ok, attachment} =
             Attachments.create_attachment(%{path: key, storage: :s3, content_type: "image/webp"})

    assert :ok = Uploads.generate_variants_for_attachment(attachment.id)
    persisted = Attachments.get_attachment!(attachment.id)
    assert_receive {:s3_put, "/test-uploads/uploads/resizable_thumb.webp", "image/webp", _}
    assert persisted.variants["thumb"] == nil
    assert Uploads.variant_path(persisted, "thumb") == key
  end

  test "includes the temporary S3 session token in signed URLs", context do
    CaseManager.S3UploadConfigHelper.put_s3_upload_config(context, %{
      host: "objects.example.org",
      addressing_style: :path,
      session_token: "test-token"
    })

    assert {:ok, url} = Uploads.presign_get("uploads/example.png")
    assert URI.decode_query(URI.parse(url).query)["X-Amz-Security-Token"] == "test-token"
  end

  test "rejects an unsupported S3 addressing style" do
    assert_raise ArgumentError, ~r/invalid s3_upload addressing_style/, fn ->
      Uploads.s3_addressing_style(%{addressing_style: "path"})
    end
  end

  test "builds default S3 endpoints and preserves an already bucket-qualified host", context do
    for host <- [nil, ""] do
      config = %{bucket: "test-uploads", region: "eu-west-1", host: host, addressing_style: nil}
      assert Uploads.s3_url(config) == "https://test-uploads.s3.eu-west-1.amazonaws.com/"

      assert Uploads.s3_url(%{config | addressing_style: :path}, "uploads/file.pdf") ==
               "https://s3.eu-west-1.amazonaws.com/test-uploads/uploads/file.pdf"
    end

    CaseManager.S3UploadConfigHelper.put_s3_upload_config(context, %{
      bucket: "test-uploads",
      host: "test-uploads.objects.example.org",
      session_token: "",
      addressing_style: :virtual_host
    })

    assert {:ok, url} = Uploads.presign_get("uploads/example.png")
    assert URI.parse(url).host == "test-uploads.objects.example.org"
    refute Map.has_key?(URI.decode_query(URI.parse(url).query), "X-Amz-Security-Token")
  end

  test "retains a corrupt image attachment without reporting successful variant metadata" do
    Uploads.ensure_local_uploads_dir!()
    key = "uploads/corrupt-#{System.unique_integer([:positive])}.png"
    original = Uploads.local_attachment_absolute_path!(key)
    on_exit(fn -> File.rm(original) end)
    File.write!(original, "not a PNG image")

    assert {:ok, attachment} =
             Attachments.create_attachment(%{
               path: key,
               storage: :local,
               content_type: "image/png"
             })

    assert :ok = Uploads.generate_variants_for_attachment(attachment.id)
    persisted = Attachments.get_attachment!(attachment.id)
    assert {persisted.width, persisted.height, persisted.variants} == {nil, nil, %{}}
  end

  def init(options), do: options

  def call(%Plug.Conn{method: "GET"} = conn, {_test_pid, :missing}) do
    Plug.Conn.send_resp(conn, 404, "")
  end

  def call(%Plug.Conn{method: "GET"} = conn, {test_pid, png}) do
    call(conn, {test_pid, png, 200})
  end

  def call(%Plug.Conn{method: "GET"} = conn, {test_pid, image, _put_status}) do
    send(test_pid, {:s3_get, conn.request_path})

    conn
    |> Plug.Conn.put_resp_content_type("image/png")
    |> Plug.Conn.send_resp(200, image)
  end

  def call(%Plug.Conn{method: "PUT"} = conn, {test_pid, image}) do
    call(conn, {test_pid, image, 200})
  end

  def call(%Plug.Conn{method: "PUT"} = conn, {test_pid, _image, status}) do
    {:ok, body, conn} = Plug.Conn.read_body(conn)
    [content_type] = Plug.Conn.get_req_header(conn, "content-type")
    send(test_pid, {:s3_put, conn.request_path, content_type, body})
    Plug.Conn.send_resp(conn, status, "")
  end

  defp query(url), do: url |> URI.parse() |> Map.fetch!(:query) |> URI.decode_query()
end
