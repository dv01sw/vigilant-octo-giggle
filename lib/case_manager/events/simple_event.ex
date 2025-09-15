defmodule CaseManager.Events.SimpleEvent do
  use Ecto.Schema
  import Ecto.Changeset
  require Logger

  @derive {
    Flop.Schema,
    filterable: [:type, :title], sortable: [:received_at]
  }

  @primary_key false
  embedded_schema do
    field :body, :string
    field :from, :string
    field :received_at, :utc_datetime
    field :title, :string
    field :type, :string, default: "manual"
    field :metadata, :map
    field :deleted_at, :utc_datetime
    field :source_id, :string
  end

  @doc false
  def changeset(event, attrs) do
    event
    |> cast(attrs, [:type, :received_at, :body, :title, :from, :metadata, :source_id, :deleted_at])
    # Only require body, type has a default
    |> validate_required([:body])
  end
end
