defmodule CaseManager.ActorsFixtures do
  @moduledoc """
  This module defines test helpers for creating
  entities via the `CaseManager.Actors` context.
  """

  @doc """
  Generate a actor.
  """
  def actor_fixture(attrs \\ %{}) do
    {:ok, actor} =
      attrs
      |> Enum.into(%{
        description: "some description",
        name: "some name",
        type: :ngo,
        favorite: true
      })
      |> CaseManager.Actors.create_actor()

    actor
  end
end
