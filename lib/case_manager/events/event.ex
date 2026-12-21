defmodule CaseManager.Events.Event do
  use Ecto.Schema
  use Flop.Schema
  import Ecto.Changeset
  alias CaseManager.Cases
  alias CaseManager.Cases.Case
  import CaseManager.ChangesetValidators

  @flop_options [
    filterable: [:type, :title],
    sortable: [:received_at]
  ]

  schema "events" do
    field :body, :string
    field :from, :string
    field :received_at, :utc_datetime
    field :title, :string
    field :type, :string, default: "log_entry"
    field :metadata, :map
    field :deleted_at, :utc_datetime
    field :source_id, :string
    field :timestamp, :utc_datetime

    belongs_to :user, CaseManager.Accounts.User

    # TODO disect non json error when activating a non existing column
    # field :edited_at, :utc_datetime

    many_to_many :cases, Case,
      join_through: "cases_events",
      on_replace: :delete

    many_to_many :attachments, CaseManager.Attachments.Attachment,
      join_through: "events_attachments",
      on_replace: :delete

    timestamps(type: :utc_datetime)
  end

  @doc false
  def changeset(event, attrs) do
    event
    |> source_changeset(attrs)
    |> assign_cases(attrs[:cases] || attrs["cases"])
    |> cast_assoc(:attachments)
    |> validate_body_not_empty_if_no_attachment()
  end

  @doc false
  def source_changeset(event, attrs) do
    event
    |> cast(attrs, [:type, :received_at, :body, :title, :from, :metadata, :source_id, :timestamp])
    |> validate_required([:type])
    |> truncate_field(:body, 65_535)
    |> put_timestamp_if_nil(:received_at)
    |> unique_constraint([:type, :source_id], name: :events_type_source_id_index)
  end

  def changeset(event, attrs, user) do
    event
    |> changeset(attrs)
    |> put_assoc(:user, user)
  end

  defp validate_body_not_empty_if_no_attachment(changeset) do
    attachments = get_field(changeset, :attachments, [])

    if Enum.empty?(attachments) do
      validate_required(changeset, :body)
    else
      changeset
    end
  end

  defp assign_cases(changeset, nil), do: changeset

  defp assign_cases(changeset, []), do: put_assoc(changeset, :cases, [])

  defp assign_cases(changeset, cases) when is_binary(cases) do
    assign_cases(changeset, [cases])
  end

  defp assign_cases(changeset, cases) when is_list(cases) and is_binary(hd(cases)) do
    put_assoc(changeset, :cases, Cases.get_cases(cases))
  end

  defp assign_cases(changeset, cases) when is_list(cases) and is_struct(hd(cases), Case) do
    put_assoc(changeset, :cases, cases)
  end
end
