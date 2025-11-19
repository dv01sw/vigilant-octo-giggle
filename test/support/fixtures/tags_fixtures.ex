defmodule CaseManager.TagsFixtures do
  @moduledoc """
  This module defines test helpers for creating
  entities via the `CaseManager.Tags` context.
  """

  @doc """
  Generate a tag.
  """
  def tag_fixture(attrs \\ %{}) do
    {:ok, tag} =
      attrs
      |> Enum.into(%{
        color: "some color",
        comment: "some comment",
        name: "some name"
      })
      |> CaseManager.Tags.create_tag()

    tag
  end
end
