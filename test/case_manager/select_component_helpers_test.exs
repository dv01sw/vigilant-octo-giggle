defmodule CaseManager.SelectComponentHelpersTest do
  use CaseManager.DataCase, async: true

  import CaseManager.ActorsFixtures
  import CaseManager.CasesFixtures

  alias CaseManager.Actors.Actor
  alias CaseManager.SelectComponentHelpers

  test "resolves submitted identifiers to actors and treats a blank selection as empty" do
    actor = actor_fixture()

    assert SelectComponentHelpers.get_assoc_from_form(Actor, [%{"id" => to_string(actor.id)}]) ==
             [actor]

    assert SelectComponentHelpers.get_assoc_from_form(Actor, %{"0" => %{"id" => actor.id}}) ==
             [actor]

    assert SelectComponentHelpers.get_assoc_from_form(Actor, [{"0", actor}]) == [actor]
    assert SelectComponentHelpers.get_assoc_from_form(Actor, [actor]) == [actor]
    assert SelectComponentHelpers.get_assoc_from_form(Actor, [""]) == []
    assert SelectComponentHelpers.get_assoc_from_form(Actor, []) == []
  end

  test "preserves names for new actors in indexed form params" do
    params = %{
      "0" => %{"name" => "Alpha"},
      "1" => %{"id" => "", "name" => "Bravo"},
      "2" => %{"id" => "not-an-id", "name" => "Charlie"}
    }

    actors = SelectComponentHelpers.get_assoc_from_form(Actor, params)

    assert MapSet.new(actors) ==
             MapSet.new([%{name: "Alpha"}, %{name: "Bravo"}, %{name: "Charlie"}])
  end

  test "a blank submitted selection removes existing associations" do
    actor = actor_fixture()
    case_record = case_fixture()
    Repo.insert_all("cases_actors_outcome", [%{case_id: case_record.id, actor_id: actor.id}])
    case_record = Repo.preload(case_record, :actors_outcome)
    changeset = Ecto.Changeset.change(case_record)

    updated =
      SelectComponentHelpers.put_assoc_from_form(
        changeset,
        :actors_outcome,
        %{"actors_outcome" => [""]},
        Actor
      )

    assert Ecto.Changeset.get_field(updated, :actors_outcome) == []
  end
end
