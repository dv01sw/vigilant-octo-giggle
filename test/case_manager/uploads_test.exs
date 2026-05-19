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
    assert {:ok, put_url} = Uploads.presign_put_key("uploads/file.pdf")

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
end
