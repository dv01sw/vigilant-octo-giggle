defmodule CaseManager.ActorsTest do
  use CaseManager.DataCase, async: true

  alias CaseManager.Actors
  import CaseManager.ActorsFixtures
  alias CaseManager.Actors.Actor

  describe "actors" do
    @invalid_attrs %{name: nil, type: nil, description: nil}

    test "list_actors/0 returns all actors" do
      actor = actor_fixture()
      assert Actors.list_actors() == [actor]
    end

    test "get_actor!/1 returns the actor with given id" do
      actor = actor_fixture()
      assert Actors.get_actor!(actor.id) == actor
    end

    test "create_actor/1 with valid data creates a actor" do
      valid_attrs = %{name: "some name", type: :ngo, description: "some description"}

      assert {:ok, %Actor{} = actor} = Actors.create_actor(valid_attrs)
      assert actor.name == "some name"
      assert actor.type == :ngo
      assert actor.description == "some description"
    end

    test "create_actor/1 with invalid data returns error changeset" do
      assert {:error, %Ecto.Changeset{}} = Actors.create_actor(@invalid_attrs)
    end

    test "update_actor/2 with valid data updates the actor" do
      actor = actor_fixture()

      update_attrs = %{
        name: "some updated name",
        type: :frontex,
        description: "some updated description",
        favorite: true,
        emails: "updated@example.com"
      }

      assert {:ok, %Actor{} = actor} = Actors.update_actor(actor, update_attrs)
      assert actor.name == "some updated name"
      assert actor.type == :frontex
      assert actor.favorite == true
      assert actor.description == "some updated description"
      assert actor.emails == "updated@example.com"
    end

    test "update_actor/2 with invalid data returns error changeset" do
      actor = actor_fixture()
      assert {:error, %Ecto.Changeset{}} = Actors.update_actor(actor, @invalid_attrs)
      assert actor == Actors.get_actor!(actor.id)
    end

    test "delete_actor/1 deletes the actor" do
      actor = actor_fixture()
      assert {:ok, %Actor{}} = Actors.delete_actor(actor)
      assert_raise Ecto.NoResultsError, fn -> Actors.get_actor!(actor.id) end
    end

    test "change_actor/1 returns a actor changeset" do
      actor = actor_fixture()
      assert %Ecto.Changeset{} = Actors.change_actor(actor)
    end
  end

  describe "merge_actors/2" do
    test "rejects merging an actor with itself" do
      actor = actor_fixture()

      assert {:error, "Cannot merge an actor with itself"} = Actors.merge_actors(actor, actor)
      assert Actors.get_actor!(actor.id).id == actor.id
    end

    test "successfully merges two actors and their associations" do
      # Create two actors
      {:ok, actor1} = Actors.create_actor(%{name: "Original Actor"})
      {:ok, actor2} = Actors.create_actor(%{name: "Actor to Merge"})

      # Create some case associations for both actors
      {:ok, case1} =
        CaseManager.Cases.create_case(%{
          name: "AP0011-2011",
          status: :open,
          occurred_at: DateTime.utc_now()
        })

      {:ok, case2} =
        CaseManager.Cases.create_case(%{
          name: "AP0111-2011",
          status: :open,
          occurred_at: DateTime.utc_now()
        })

      Repo.insert_all("cases_actors_alerted", [
        %{
          case_id: case2.id,
          actor_id: actor2.id
        },
        %{
          case_id: case1.id,
          actor_id: actor1.id
        }
      ])

      # Perform the merge
      assert {:ok, result} = Actors.merge_actors(actor2, actor1)

      # Verify the results
      assert result.delete_actor.id == actor2.id

      # Check that all associations were transferred
      alerted_actors =
        from(ca in "cases_actors_alerted",
          select: %{case_id: ca.case_id, actor_id: ca.actor_id},
          where: ca.actor_id == ^actor1.id
        )
        |> Repo.all()

      assert length(alerted_actors) == 2

      # Verify the merged actor no longer exists
      assert_raise Ecto.NoResultsError, fn ->
        Actors.get_actor!(actor2.id)
      end
    end

    test "handles merging actors with overlapping case associations" do
      {:ok, case1} =
        CaseManager.Cases.create_case(%{
          name: "AP3001-2011",
          status: :open,
          occurred_at: DateTime.utc_now()
        })

      {:ok, actor1} = Actors.create_actor(%{name: "Original Actor"})
      {:ok, actor2} = Actors.create_actor(%{name: "Actor to Merge"})

      # Create overlapping associations
      Repo.insert_all("cases_actors_alerted", [
        %{
          case_id: case1.id,
          actor_id: actor1.id
        },
        %{
          case_id: case1.id,
          actor_id: actor2.id
        }
      ])

      # Merge should succeed
      assert {:ok, _result} = Actors.merge_actors(actor2, actor1)

      # Verify we don't have duplicate associations
      alerted_count =
        from(ca in "cases_actors_alerted",
          where: ca.actor_id == ^actor1.id and ca.case_id == ^case1.id
        )
        |> Repo.aggregate(:count)

      assert alerted_count == 1
    end

    test "returns error when trying to merge non-existent actors" do
      {:ok, actor1} = Actors.create_actor(%{name: "Original Actor"})

      non_existent_actor = %CaseManager.Actors.Actor{id: 9999}

      assert {:error, :delete_actor, _, _} = Actors.merge_actors(non_existent_actor, actor1)
    end
  end

  describe "match_actor_name/1" do
    test "matches exact actor name" do
      actor = actor_fixture(%{name: "Sea Watch"})
      assert Actors.match_actor_name("Sea Watch") == actor
    end

    test "matches case insensitive" do
      actor = actor_fixture(%{name: "Sea Watch"})
      assert Actors.match_actor_name("sea watch") == actor
      assert Actors.match_actor_name("SEA WATCH") == actor
    end

    test "matches similar names above threshold" do
      actor = actor_fixture(%{name: "Médecins Sans Frontières"})
      assert Actors.match_actor_name("Medecins Sans Frontieres") == actor
      assert Actors.match_actor_name("Medicins Sans Frontiers") == actor
    end

    test "matches alternative names" do
      actor =
        actor_fixture(%{
          name: "OV",
          alternative_names: "Ocean Viking"
        })

      assert Actors.match_actor_name("OV") == actor
      assert Actors.match_actor_name("Ocean Viking") == actor
    end

    test "returns nil when no close match found" do
      _actor = actor_fixture(%{name: "Sea Watch"})
      assert Actors.match_actor_name("Completely Different Name") == nil
    end

    test "matches closest name when multiple similar exist" do
      actor1 = actor_fixture(%{name: "Sea Watch"})
      _actor2 = actor_fixture(%{name: "Sea Watch 2"})

      assert Actors.match_actor_name("Sea Watch") == actor1
    end
  end
end
