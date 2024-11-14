defmodule CaseManager.Actors.Actor do
  use Ecto.Schema
  import Ecto.Changeset

  @derive {
    Flop.Schema,
    filterable: [:name, :type, :favorite],
    sortable: [:name],
    default_order: %{
      order_by: [:name],
      order_directions: [:desc, :asc]
    }
  }

  schema "actors" do
    field :name, :string
    field :type, Ecto.Enum, values: [:ngo, :frontex, :merv, :state]
    field :description, :string
    field :favorite, :boolean, default: false

    timestamps(type: :utc_datetime)
  end

  @doc false
  def changeset(actor, attrs) do
    actor
    |> cast(attrs, [:name, :description, :type])
    |> validate_required([:name])
    |> unique_constraint(:name)
  end
end
