defmodule CaseManager.Cases.Case do
  use Ecto.Schema
  import Ecto.Query, warn: false

  import Ecto.Changeset
  import CaseManager.ChangesetValidators
  alias CaseManager.Repo

  alias CaseManager.CaseNationalities.CaseNationality
  alias CaseManager.Actors.Actor
  import CaseManager.Cases.CaseNameTools

  def get_preload_keys do
    pos_query = from p in CaseManager.Positions.Position, order_by: [asc: p.timestamp]

    [
      :events,
      :nationalities,
      :departure_place,
      :arrival_place,
      :passengers,
      :actors_alerted,
      :actors_outcome,
      :actors_other,
      :actors_authorities,
      :actors_disembarked,
      :actors_assisted,
      :tags,
      positions: pos_query
    ]
  end

  @derive {
    Flop.Schema,
    filterable: [:status, :name, :occurred_at, :outcome, :actors_involved_generated],
    sortable: [:name, :occurred_at, :chat_date],
    default_order: %{
      order_by: [:occurred_at],
      order_directions: [:desc, :asc]
    }
  }

  @primary_key {:id, CaseManager.StringId, autogenerate: true}
  schema "cases" do
    # Base data
    field :name, :string
    field :subtitle, :string
    field :notes, :string

    ## Status
    ### There are Postgres check constraints for this field
    ### You need to create a migration to update them if adding new values
    field :status, Ecto.Enum,
      values: [
        :open,
        :ready_for_documentation,
        :closed,
        :ready_for_review,
        :queued
      ]

    field :occurred_at, :utc_datetime

    # Departure
    field :departure_country, :string

    belongs_to :departure_place,
               CaseManager.Places.Place,
               foreign_key: :departure_id,
               type: :id

    field :departed_at, :utc_datetime

    ## SAR Zone
    ### There are Postgres check constraints for this field
    ### You need to create a migration to update them if adding new values
    field :sar_zone, Ecto.Enum,
      values: [
        :sar1,
        :sar2,
        :sar3
      ]

    ## Involved parties
    field :phone_number, :string
    field :authorities_details, :string
    field :alerted_at, :utc_datetime

    # The Boat

    ## Boat type
    ### There are Postgres check constraints for this field
    ### You need to create a migration to update them if adding new values
    field :boat_type, Ecto.Enum,
      values: [
        :unknown,
        :rubber,
        :wood,
        :iron,
        :fiberglass,
        :fishing_vessel,
        :other,
        :sailing
      ]

    field :boat_notes, :string
    field :boat_attributes, {:array, :string}
    field :boat_condition, :string

    ## Boat color
    ### There are Postgres check constraints for this field
    ### You need to create a migration to update them if adding new values

    field :boat_colors, {:array, Ecto.Enum},
      values: [
        :unknown,
        :black,
        :blue,
        :brown,
        :gray,
        :green,
        :other,
        :red,
        :white,
        :yellow
      ]

    ## Boat engine failure
    ### There are Postgres check constraints for this field
    ### You need to create a migration to update them if adding new values
    field :boat_number_of_engines, :integer
    field :boat_number_of_engines_running, :integer

    # People on Board
    field :pob_total, :integer
    ## Currently not exposed in UI
    field :pob_total_estimated, :boolean
    field :pob_men, :integer
    field :pob_women, :integer
    field :pob_minors, :integer
    field :pob_gender_ambiguous, :integer
    field :pob_medical_cases, :integer
    field :people_dead, :integer
    field :people_missing, :integer

    has_many :nationalities, CaseNationality, on_replace: :delete

    ## Outcome
    ### There are Postgres check constraints for this field
    ### You need to create a migration to update them if adding new values
    field :outcome, Ecto.Enum,
      values: [
        :unknown,
        # TODO here country otherwise code.
        :interception_libya,
        :interception_tn,
        :interception_eg,
        :interception,
        :rescue,
        :ngo_rescue,
        :afm_rescue,
        :hcg_rescue,
        :italy_rescue,
        :merv_interception,
        :merv_rescue,
        :returned,
        :arrived,
        :autonomous,
        :empty_boat,
        :shipwreck,
        :frontex_rescue
      ]

    field :arrived_at, :utc_datetime

    ### Deprecated
    field :place_of_arrival, :string

    belongs_to :arrival_place,
               CaseManager.Places.Place,
               foreign_key: :arrival_id,
               type: :id

    field :arrival_country, :string

    field :followup_needed, :boolean

    # Meta
    field :source, :string
    field :urls, :string
    field :internal_url, :string
    field :chat_date, :utc_datetime
    field :imported_from, :string

    field :new_actor, :string, virtual: true
    field :new_actors_outcome, :string, virtual: true
    field :new_actors_other, :string, virtual: true
    field :new_actors_alerted, :string, virtual: true
    field :new_actors_authorities, :string, virtual: true
    field :new_actors_disembarked, :string, virtual: true
    field :new_actors_assisted, :string, virtual: true

    has_many :positions, CaseManager.Positions.Position,
      foreign_key: :case_id,
      on_replace: :delete

    has_many :passengers, CaseManager.Passengers.Passenger, on_replace: :delete

    many_to_many :events, CaseManager.Events.Event, join_through: "cases_events"

    many_to_many :actors_alerted, CaseManager.Actors.Actor,
      join_through: "cases_actors_alerted",
      unique: true,
      on_replace: :delete

    many_to_many :actors_outcome, CaseManager.Actors.Actor,
      join_through: "cases_actors_outcome",
      unique: true,
      on_replace: :delete

    many_to_many :actors_other, CaseManager.Actors.Actor,
      join_through: "cases_actors_other",
      unique: true,
      on_replace: :delete

    many_to_many :actors_authorities, CaseManager.Actors.Actor,
      join_through: "cases_actors_authorities",
      unique: true,
      on_replace: :delete

    many_to_many :actors_disembarked, CaseManager.Actors.Actor,
      join_through: "cases_actors_disembarked",
      unique: true,
      on_replace: :delete

    many_to_many :actors_assisted, CaseManager.Actors.Actor,
      join_through: "cases_actors_assisted",
      unique: true,
      on_replace: :delete

    many_to_many :tags, CaseManager.Tags.Tag,
      join_through: "cases_tags",
      unique: true,
      on_replace: :delete

    field :actors_involved_generated, :string

    # Use created_at as timestamp key
    timestamps(inserted_at: :created_at, type: :utc_datetime)
    field :base_updated_at, :utc_datetime, virtual: true
  end

  @doc false
  def changeset(case, attrs) do
    case
    |> cast(attrs, [
      :notes,
      :name,
      :subtitle,
      :status,
      :created_at,
      :occurred_at,
      :departure_country,
      :departure_id,
      :departed_at,
      :sar_zone,
      :phone_number,
      :authorities_details,
      :boat_type,
      :boat_notes,
      :boat_colors,
      :boat_attributes,
      :boat_condition,
      :boat_number_of_engines,
      :boat_number_of_engines_running,
      :pob_total,
      :pob_total_estimated,
      :pob_men,
      :pob_women,
      :pob_minors,
      :pob_gender_ambiguous,
      :pob_medical_cases,
      :people_dead,
      :people_missing,
      :outcome,
      :arrived_at,
      :place_of_arrival,
      :arrival_id,
      :arrival_country,
      :followup_needed,
      :source,
      :urls,
      :internal_url,
      :chat_date,
      :imported_from,
      :alerted_at,
      :base_updated_at
    ])
    |> validate_required([:name, :status, :occurred_at])
    |> validate_name()
    |> put_timestamp_if_nil(:created_at)
    |> cast_assoc(:positions,
      sort_param: :positions_sort,
      drop_param: :positions_drop,
      with: &CaseManager.Positions.Position.internal_changeset/2
    )
    |> cast_assoc(:nationalities,
      sort_param: :nationalities_sort,
      drop_param: :nationalities_drop
    )
    |> cast_assoc(:passengers,
      sort_param: :passengers_sort,
      drop_param: :passengers_drop
    )
    |> unique_constraint(:name)
    |> check_constraint(:boat_colors, name: "cases_boat_colors_check")
    |> check_constraint(:name,
      name: "cases_name_parts_check",
      message: "There is already a case with one of these identifiers"
    )
    |> check_constraint(:outcome, name: "outcome_constraint")
    |> validate_change(:occurred_at, &validate_date/2)
    |> validate_change(:alerted_at, &validate_date/2)
    |> validate_change(:departed_at, &validate_date/2)
    |> validate_change(:arrived_at, &validate_date/2)
    |> validate_date_differences()
    |> maybe_put_assoc(:actors_other, attrs, with: &get_actors_from_form/1)
    |> maybe_put_assoc(:actors_alerted, attrs, with: &get_actors_from_form/1)
    |> maybe_put_assoc(:actors_outcome, attrs, with: &get_actors_from_form/1)
    |> maybe_put_assoc(:actors_authorities, attrs, with: &get_actors_from_form/1)
    |> maybe_put_assoc(:actors_disembarked, attrs, with: &get_actors_from_form/1)
    |> maybe_put_assoc(:actors_assisted, attrs, with: &get_actors_from_form/1)
  end

  def api_changeset(case, attrs) do
    changeset(case, attrs)
    |> cast_assoc(:events)
  end

  def api_update_changeset(case, attrs) do
    changeset(case, attrs)
    |> cast_assoc(:events)
    |> validate_required([:base_updated_at])
    |> validate_base_updated_at()
  end

  defp get_actors_from_form([""]), do: []

  defp get_actors_from_form(params) do
    Enum.map(params, fn
      %CaseManager.Actors.Actor{} = actor ->
        actor

      {_, actor} when is_map(actor) ->
        case actor["id"] do
          "" -> %{name: actor["name"]}
          id -> Repo.get(Actor, String.to_integer(id)) || %{name: actor["name"]}
        end
    end)
  end

  defp maybe_put_assoc(changeset, assoc, attrs, opts) do
    if resource = attrs[to_string(assoc)] || attrs[assoc] do
      with_fn = Keyword.get(opts, :with, & &1)
      put_assoc(changeset, assoc, with_fn.(resource))
    else
      changeset
    end
  end

  defp validate_date(field, date) do
    cond do
      Date.compare(date, ~D[2019-01-01]) == :lt ->
        [{field, "Date must be 2019 or later"}]

      Date.compare(date, Date.add(Date.utc_today(), 30)) == :gt ->
        [{field, "Date is in the future"}]

      true ->
        []
    end
  end

  defp validate_base_updated_at(changeset) do
    case get_field(changeset, :base_updated_at) do
      nil ->
        changeset

      base_updated_at ->
        current_updated_at = get_field(changeset, :updated_at)

        if current_updated_at && DateTime.compare(base_updated_at, current_updated_at) != :eq do
          add_error(
            changeset,
            :base_updated_at,
            "The case has been updated since the last API call. Please refresh it and submit again.
            Server:#{inspect(current_updated_at)}, Submitted:#{inspect(base_updated_at)}"
          )
        else
          changeset
        end
    end
  end

  defp validate_date_differences(changeset) do
    date_fields = [:occurred_at, :alerted_at, :departed_at, :arrived_at]

    Enum.reduce(date_fields, changeset, fn field, acc ->
      case get_change(acc, field) do
        nil -> acc
        date -> validate_date_difference(acc, field, date, date_fields)
      end
    end)
  end

  defp validate_date_difference(changeset, field, date, date_fields) do
    other_dates = Enum.reject(date_fields, &(&1 == field))

    Enum.reduce(other_dates, changeset, fn other_field, acc ->
      other_date = get_field(acc, other_field)

      cond do
        other_date == nil ->
          acc

        abs(Date.diff(date, other_date)) > 30 ->
          add_error(acc, field, "Date cannot be more than 30 days apart from #{other_field}")

        true ->
          acc
      end
    end)
  end

  # Ensure that all case names are valid
  defp validate_name(changeset) do
    current_value = get_field(changeset, :name)

    case current_value do
      nil ->
        changeset

      value ->
        if valid_case_names?(value) do
          changeset
        else
          add_error(
            changeset,
            :name,
            "Identifiers must be a prefix (#{valid_case_prefixes() |> Enum.join(", ")}) followed directly by a four digit number, followed by a dash and the year. Example: #{valid_case_prefixes() |> List.first()}0001-2024"
          )
        end
    end
  end
end
