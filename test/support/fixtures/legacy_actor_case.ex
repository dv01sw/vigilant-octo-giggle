defmodule CaseManager.LegacyActorCase do
  use Ecto.Schema

  schema "cases" do
    field :alerted_by, :string, virtual: true
    field :actors_involved, :string, virtual: true
    field :outcome_actors, :string, virtual: true
    field :authorities_alerted, :string, virtual: true
    field :disembarked_by, :string, virtual: true

    many_to_many :actors_alerted, CaseManager.Actors.Actor, join_through: "cases_actors_alerted"
    many_to_many :actors_other, CaseManager.Actors.Actor, join_through: "cases_actors_other"
    many_to_many :actors_outcome, CaseManager.Actors.Actor, join_through: "cases_actors_outcome"

    many_to_many :actors_authorities, CaseManager.Actors.Actor,
      join_through: "cases_actors_authorities"

    many_to_many :actors_disembarked, CaseManager.Actors.Actor,
      join_through: "cases_actors_disembarked"
  end
end
