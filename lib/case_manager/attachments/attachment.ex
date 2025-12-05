defmodule CaseManager.Attachments.Attachment do
  use Ecto.Schema
  import Ecto.Changeset

  schema "attachment" do
    field :path, :string
    field :storage, Ecto.Enum, values: [:local, :s3]
    timestamps(type: :utc_datetime)
  end

  @doc false
  def changeset(attachment, attrs) do
    attachment
    |> cast(attrs, [:path])
    |> validate_required([:path])
  end
end
