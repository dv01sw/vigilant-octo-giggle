defmodule CaseManager.AttachmentsTest do
  use CaseManager.DataCase

  alias CaseManager.Attachments

  describe "attachment" do
    alias CaseManager.Attachments.Attachment

    import CaseManager.AttachmentsFixtures

    @invalid_attrs %{path: nil}

    test "list_attachment/0 returns all attachment" do
      attachment = attachment_fixture()
      assert Attachments.list_attachment() == [attachment]
    end

    test "get_attachment!/1 returns the attachment with given id" do
      attachment = attachment_fixture()
      assert Attachments.get_attachment!(attachment.id) == attachment
    end

    test "create_attachment/1 rejects local paths with '..' segments" do
      for path <- ["a/../../etc/passwd", "uploads/x/../../../etc/passwd", "./../etc"] do
        assert {:error, changeset} =
                 Attachments.create_attachment(%{path: path, storage: :local})

        assert "must stay within uploads storage" in errors_on(changeset).path
      end

      assert {:error, changeset} =
               Attachments.create_attachment(%{
                 path: "uploads/ok.png",
                 storage: :local,
                 variants: %{"thumb" => %{"path" => "uploads/a/../../x.png"}}
               })

      assert "contains an unsafe local path" in errors_on(changeset).variants
    end

    test "create_attachment/1 with valid data creates a attachment" do
      valid_attrs = %{
        path: "some path",
        original_filename: "report.pdf",
        storage: :s3,
        content_type: "application/pdf"
      }

      assert {:ok, %Attachment{} = attachment} = Attachments.create_attachment(valid_attrs)
      assert attachment.path == "some path"
      assert attachment.original_filename == "report.pdf"
      assert attachment.storage == :s3
      assert attachment.content_type == "application/pdf"
    end

    test "create_attachment/1 defaults storage to local" do
      assert {:ok, %Attachment{} = attachment} =
               Attachments.create_attachment(%{
                 path: "some path",
                 original_filename: "report.pdf",
                 content_type: "application/pdf"
               })

      assert attachment.storage == :local
    end

    test "normalizes stored local variant paths while preserving dimensions" do
      assert {:ok, attachment} =
               Attachments.create_attachment(%{
                 path: "uploads/original.png",
                 storage: :local,
                 content_type: "image/png",
                 variants: %{
                   "thumb" => %{"path" => "original_thumb.png", "width" => 80, "height" => 40},
                   "medium" => %{
                     "path" => "uploads/original_medium.png",
                     "width" => 160,
                     "height" => 80
                   }
                 }
               })

      assert attachment.variants["thumb"] ==
               %{"path" => "uploads/original_thumb.png", "width" => 80, "height" => 40}

      assert attachment.variants["medium"]["path"] == "uploads/original_medium.png"
    end

    test "create_attachment/1 with invalid data returns error changeset" do
      assert {:error, %Ecto.Changeset{}} = Attachments.create_attachment(@invalid_attrs)
    end

    test "update_attachment/2 with valid data updates the attachment" do
      attachment = attachment_fixture()

      update_attrs = %{
        path: "some updated path",
        original_filename: "image.png",
        storage: :s3,
        content_type: "image/png"
      }

      assert {:ok, %Attachment{} = attachment} =
               Attachments.update_attachment(attachment, update_attrs)

      assert attachment.path == "some updated path"
      assert attachment.original_filename == "image.png"
      assert attachment.storage == :s3
      assert attachment.content_type == "image/png"
    end

    test "update_attachment/2 with invalid data returns error changeset" do
      attachment = attachment_fixture()

      assert {:error, %Ecto.Changeset{}} =
               Attachments.update_attachment(attachment, @invalid_attrs)

      assert attachment == Attachments.get_attachment!(attachment.id)
    end

    test "delete_attachment/1 deletes the attachment" do
      attachment = attachment_fixture()
      assert {:ok, %Attachment{}} = Attachments.delete_attachment(attachment)
      assert_raise Ecto.NoResultsError, fn -> Attachments.get_attachment!(attachment.id) end
    end

    test "change_attachment/1 returns a attachment changeset" do
      attachment = attachment_fixture()
      assert %Ecto.Changeset{} = Attachments.change_attachment(attachment)
    end
  end
end
