defmodule CaseManager.AttachmentsFixtures do
  @moduledoc """
  This module defines test helpers for creating
  entities via the `CaseManager.Attachments` context.
  """

  @doc """
  Generate a attachment.
  """
  def attachment_fixture(attrs \\ %{}) do
    {:ok, attachment} =
      attrs
      |> Enum.into(%{
        path: "some path"
      })
      |> CaseManager.Attachments.create_attachment()

    attachment
  end
end
