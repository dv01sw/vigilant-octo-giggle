defmodule CaseManager.EventsTest do
  use CaseManager.DataCase, async: true

  alias CaseManager.Events
  alias CaseManager.Events.Event

  import CaseManager.EventsFixtures
  import CaseManager.CasesFixtures

  describe "events" do
    @invalid_attrs %{
      body: nil,
      case_id: nil,
      title: nil,
      type: nil
    }

    test "list_events/0 returns all events" do
      event = event_fixture()
      assert Events.list_events() == [event]
    end

    test "get_event!/1 returns the event with given id" do
      event = event_fixture()
      assert Events.get_event!(event.id, false) == event
    end

    test "create_event/1 with valid data creates a event" do
      valid_attrs = %{
        body: "some body",
        case_id: "some case_id",
        title: "some title",
        type: "some type"
      }

      assert {:ok, %Event{} = event} = Events.create_event(valid_attrs)
      assert event.body == "some body"
      assert event.title == "some title"
      assert event.type == "some type"
    end

    test "create_event/1 with no data returns error changeset" do
      assert {:error, %Ecto.Changeset{}} = Events.create_event()
    end

    test "create_event/1 can assign cases by reference" do
      case = case_fixture()

      valid_attrs = %{
        body: "some body",
        cases: [case],
        title: "some title",
        type: "some type"
      }

      assert {:ok, %Event{} = event} = Events.create_event(valid_attrs)
      assert event.body == "some body"
      assert event.title == "some title"
      assert event.type == "some type"
      assert event.cases == [case]
    end

    test "create_event/1 can assign case by id" do
      case = case_fixture()

      valid_attrs = %{
        body: "some body",
        cases: [case.id],
        title: "some title",
        type: "some type"
      }

      assert {:ok, %Event{} = event} = Events.create_event(valid_attrs)
      assert event.body == "some body"
      assert event.title == "some title"
      assert event.type == "some type"
      assert event.cases == [case]
    end

    test "update_event/2 with empty cases list clears associated cases" do
      case = case_fixture()
      event = event_fixture(%{cases: [case]})

      update_attrs = %{cases: []}

      assert {:ok, %Event{} = updated_event} = Events.update_event(event, update_attrs)
      assert updated_event.cases == []
    end

    test "create_event/1 with invalid data returns error changeset" do
      assert {:error, %Ecto.Changeset{}} = Events.create_event(@invalid_attrs)
    end

    test "update_event/2 with valid data updates the event" do
      event = event_fixture()

      update_attrs = %{
        body: "some updated body",
        title: "some updated title",
        type: "some updated type"
      }

      assert {:ok, %Event{} = event} = Events.update_event(event, update_attrs)
      assert event.body == "some updated body"
      assert event.title == "some updated title"
      assert event.type == "some updated type"
    end

    test "update_event/2 with invalid data returns error changeset" do
      event = event_fixture()
      assert {:error, %Ecto.Changeset{}} = Events.update_event(event, @invalid_attrs)
      assert event == Events.get_event!(event.id, false)
    end

    test "delete_event/1 deletes the event" do
      event = event_fixture()
      assert {:ok, %Event{}} = Events.delete_event(event)
      assert_raise Ecto.NoResultsError, fn -> Events.get_event!(event.id, false) end
    end

    test "change_event/1 returns a event changeset" do
      event = event_fixture()
      assert %Ecto.Changeset{} = Events.change_event(event)
    end
  end

  describe "create_or_update_event_from_source_id/1" do
    test "creates new event when no matching source_id or id exists" do
      attrs = %{
        source_id: "new-source",
        title: "New Event",
        body: "New Body",
        type: "manual"
      }

      assert {:ok, event} = Events.create_or_update_event_from_source_id(attrs)
      assert event.source_id == "new-source"
      assert event.title == "New Event"
    end

    test "updates existing event when matching source_id exists" do
      existing =
        event_fixture(%{source_id: "existing-source", title: "Old Title", type: "manual"})

      attrs = %{
        source_id: "existing-source",
        title: "Updated Title",
        body: "Updated Body",
        type: "manual"
      }

      assert {:ok, event} = Events.create_or_update_event_from_source_id(attrs)
      assert event.id == existing.id
      assert event.title == "Updated Title"
      assert event.body == "Updated Body"
    end

    test "creates a new event with a case" do
      case_one = case_fixture()

      attrs = %{
        source_id: "new-source-with-case",
        title: "New Event",
        body: "New Body",
        type: "manual",
        cases: [case_one]
      }

      assert {:ok, event} = Events.create_or_update_event_from_source_id(attrs)
      assert event.source_id == "new-source-with-case"
      assert event.title == "New Event"

      event_with_cases = Events.get_event!(event.id)
      assert Enum.map(event_with_cases.cases, & &1.id) == [case_one.id]
    end

    test "updates an existing event and its case association" do
      case_one = case_fixture()

      existing =
        event_fixture(%{
          source_id: "existing-source-with-case",
          title: "Old Title",
          type: "manual",
          body: "Blah",
          cases: [case_one]
        })

      case_two = case_fixture()

      attrs = %{
        source_id: "existing-source-with-case",
        title: "Updated Title",
        body: "Updated Body",
        type: "manual",
        cases: [case_two]
      }

      assert {:ok, event} = Events.create_or_update_event_from_source_id(attrs)
      assert event.id == existing.id
      assert event.title == "Updated Title"
      assert event.body == "Updated Body"

      event_with_cases = Events.get_event!(event.id)
      assert Enum.map(event_with_cases.cases, & &1.id) == [case_two.id]
    end

    test "returns error changeset when required fields are missing" do
      assert_raise Ecto.InvalidChangesetError, fn ->
        Events.create_or_update_event_from_source_id(%{})
      end
    end
  end
end
