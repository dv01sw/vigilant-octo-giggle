defmodule CaseManager.SimplePosition do
  use Ecto.Schema
  import Ecto.Changeset
  @primary_key false
  embedded_schema do
    field :lat_degree, :float
    field :lat_minute, :float
    field :lat_second, :float
    field :lon_degree, :float
    field :lon_minute, :float
    field :lon_second, :float

    field :timestamp, :utc_datetime
  end

  def changeset(position, attrs) do
    position
    |> cast(attrs, [
      :lat_degree,
      :lat_minute,
      :lat_second,
      :lon_degree,
      :lon_minute,
      :lon_second,
      :timestamp
    ])
    |> validate_required([
      :lat_degree,
      :lat_minute,
      :lat_second,
      :lon_degree,
      :lon_minute,
      :lon_second,
      :timestamp
    ])
    |> validate_number(:lat_degree, greater_than_or_equal_to: -90, less_than_or_equal_to: 90)
    |> validate_number(:lat_minute, greater_than_or_equal_to: 0, less_than: 60)
    |> validate_number(:lat_second, greater_than_or_equal_to: 0, less_than: 60)
    |> validate_number(:lon_degree, greater_than_or_equal_to: -180, less_than_or_equal_to: 180)
    |> validate_number(:lon_minute, greater_than_or_equal_to: 0, less_than: 60)
    |> validate_number(:lon_second, greater_than_or_equal_to: 0, less_than: 60)
  end
end
