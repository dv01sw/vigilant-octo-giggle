defmodule CaseManager.TagsTest do
  use CaseManager.DataCase

  alias CaseManager.Tags

  describe "tags" do
    alias CaseManager.Tags.Tag

    import CaseManager.TagsFixtures

    @invalid_attrs %{name: nil, comment: nil, color: nil}

    test "list_tags/0 returns all tags" do
      tag = tag_fixture()
      assert Tags.list_tags() == [tag]
    end

    test "get_tag!/1 returns the tag with given id" do
      tag = tag_fixture()
      assert Tags.get_tag!(tag.id) == tag
    end

    test "create_tag/1 with valid data creates a tag" do
      valid_attrs = %{name: "some name", comment: "some comment", color: "some color"}

      assert {:ok, %Tag{} = tag} = Tags.create_tag(valid_attrs)
      assert tag.name == "some name"
      assert tag.comment == "some comment"
      assert tag.color == "some color"
    end

    test "create_tag/1 with invalid data returns error changeset" do
      assert {:error, %Ecto.Changeset{}} = Tags.create_tag(@invalid_attrs)
    end

    test "update_tag/2 with valid data updates the tag" do
      tag = tag_fixture()

      update_attrs = %{
        name: "some updated name",
        comment: "some updated comment",
        color: "some updated color"
      }

      assert {:ok, %Tag{} = tag} = Tags.update_tag(tag, update_attrs)
      assert tag.name == "some updated name"
      assert tag.comment == "some updated comment"
      assert tag.color == "some updated color"
    end

    test "update_tag/2 with invalid data returns error changeset" do
      tag = tag_fixture()
      assert {:error, %Ecto.Changeset{}} = Tags.update_tag(tag, @invalid_attrs)
      assert tag == Tags.get_tag!(tag.id)
    end

    test "delete_tag/1 deletes the tag" do
      tag = tag_fixture()
      assert {:ok, %Tag{}} = Tags.delete_tag(tag)
      assert_raise Ecto.NoResultsError, fn -> Tags.get_tag!(tag.id) end
    end

    test "change_tag/1 returns a tag changeset" do
      tag = tag_fixture()
      assert %Ecto.Changeset{} = Tags.change_tag(tag)
    end
  end

  describe "merge_tags/2" do
    alias CaseManager.Tags.CasesTags
    import CaseManager.TagsFixtures
    import CaseManager.CasesFixtures

    test "merges two tags and updates references" do
      tag1 = tag_fixture(name: "tag1")
      tag2 = tag_fixture(name: "tag2")
      case1 = case_fixture(name: "DC0001-2024")

      Repo.insert!(%CasesTags{case_id: case1.id, tag_id: tag1.id})

      assert {:ok, _} = Tags.merge_tags(tag1, tag2)

      assert Repo.get_by(CasesTags, case_id: case1.id, tag_id: tag2.id)
      refute Repo.get_by(CasesTags, case_id: case1.id, tag_id: tag1.id)
      assert_raise Ecto.NoResultsError, fn -> Tags.get_tag!(tag1.id) end
    end

    test "works when both tags are already on the same case" do
      tag1 = tag_fixture(name: "tag1")
      tag2 = tag_fixture(name: "tag2")
      case1 = case_fixture(name: "DC0001-2024")

      Repo.insert!(%CasesTags{case_id: case1.id, tag_id: tag1.id})
      Repo.insert!(%CasesTags{case_id: case1.id, tag_id: tag2.id})

      assert {:ok, _} = Tags.merge_tags(tag1, tag2)

      assert Repo.get_by(CasesTags, case_id: case1.id, tag_id: tag2.id)
      refute Repo.get_by(CasesTags, case_id: case1.id, tag_id: tag1.id)
    end
  end
end
