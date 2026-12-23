defmodule CaseManager.Actors.Actor do
  use Ecto.Schema
  use Flop.Schema
  import Ecto.Changeset

  @flop_options [
    filterable: [:name, :type, :mmsi, :icao, :asset_of_interest],
    sortable: [:name],
    default_order: %{
      order_by: [:name],
      order_directions: [:asc, :desc]
    }
  ]

  schema "actors" do
    field :name, :string
    field :type, Ecto.Enum, values: [:ngo, :frontex, :merv, :state, :fishing]
    field :description, :string
    field :favorite, :boolean, default: false
    field :asset_of_interest, :boolean
    field :mmsi, :string
    field :icao, :string
    field :call_signs, :string
    field :alternative_names, :string
    field :emails, :string

    many_to_many :cases_where_alerted, CaseManager.Cases.Case,
      join_through: "cases_actors_alerted",
      unique: true,
      on_replace: :delete

    many_to_many :cases_where_outcome, CaseManager.Cases.Case,
      join_through: "cases_actors_outcome",
      unique: true,
      on_replace: :delete

    many_to_many :cases_where_other, CaseManager.Cases.Case,
      join_through: "cases_actors_other",
      unique: true,
      on_replace: :delete

    many_to_many :cases_where_authorities, CaseManager.Cases.Case,
      join_through: "cases_actors_authorities",
      unique: true,
      on_replace: :delete

    many_to_many :cases_where_disembarked, CaseManager.Cases.Case,
      join_through: "cases_actors_disembarked",
      unique: true,
      on_replace: :delete

    many_to_many :cases_where_assisted, CaseManager.Cases.Case,
      join_through: "cases_actors_assisted",
      unique: true,
      on_replace: :delete

    field :all_cases, {:array, :map}, virtual: true

    timestamps(type: :utc_datetime)
  end

  @doc false
  def changeset(actor, attrs) do
    actor
    |> cast(attrs, [
      :name,
      :description,
      :type,
      :favorite,
      :asset_of_interest,
      :mmsi,
      :icao,
      :call_signs,
      :alternative_names,
      :emails
    ])
    |> validate_required([:name])
    |> validate_length(:mmsi, max: 9)
    |> validate_format(:mmsi, ~r/^\d+\z/, message: "MMSI should only contain numbers")
    |> validate_length(:icao, max: 6)
    |> validate_format(:icao, ~r/^[A-F0-9]+$/,
      message: "ICAO should be uppercase and contain only numbers and A-F"
    )
    |> unique_constraint(:name)
    |> unique_constraint(:mmsi)
    |> unique_constraint(:icao)
  end
end
