defmodule CaseManager.Attachments.Attachment do
  use Ecto.Schema
  import Ecto.Changeset

  schema "attachment" do
    field :path, :string
    field :original_filename, :string
    field :storage, Ecto.Enum, values: [:local, :s3], default: :local
    field :content_type, :string
    field :width, :integer
    field :height, :integer
    field :variants, :map, default: %{}
    timestamps(type: :utc_datetime)
  end

  @doc false
  def changeset(attachment, attrs) do
    attachment
    |> cast(attrs, [
      :path,
      :original_filename,
      :storage,
      :content_type,
      :width,
      :height,
      :variants
    ])
    |> validate_required([:path, :storage])
  end
end
