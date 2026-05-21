defmodule CaseManager.EventsTest do
  use CaseManager.DataCase, async: true

  alias CaseManager.Events
  alias CaseManager.Events.Event
  alias CaseManager.Uploads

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
      assert [%Event{id: id}] = Events.list_events()
      assert id == event.id
    end

    test "list_events/0 preloads attachments" do
      attachment =
        CaseManager.AttachmentsFixtures.attachment_fixture(%{
          path: "uploads/list-events-proof.pdf",
          original_filename: "proof.pdf",
          content_type: "application/pdf"
        })

      event =
        event_fixture(%{
          attachments: [
            %{
              path: attachment.path,
              original_filename: attachment.original_filename,
              storage: attachment.storage,
              content_type: attachment.content_type
            }
          ],
          type: "log_entry"
        })

      [listed_event] = Events.list_events()

      assert listed_event.id == event.id
      assert Ecto.assoc_loaded?(listed_event.attachments)
      assert length(listed_event.attachments) == 1
      assert Enum.map(listed_event.attachments, & &1.original_filename) == ["proof.pdf"]
    end

    test "get_event!/1 returns the event with given id" do
      event = event_fixture()
      fetched_event = Events.get_event!(event.id, false)

      assert fetched_event.id == event.id
      assert fetched_event.body == event.body
      assert fetched_event.title == event.title
      assert fetched_event.type == event.type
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

    test "create_event/1 broadcasts event_created and requests image variant generation" do
      Events.subscribe()
      Uploads.subscribe()

      assert {:ok, %Event{} = event} =
               Events.create_event(%{
                 type: "log_entry",
                 cases: [],
                 attachments: [
                   %{
                     path: "uploads/event-attachment.png",
                     storage: :local,
                     content_type: "image/png"
                   }
                 ]
               })

      event_id = event.id
      [attachment] = event.attachments

      assert_receive {:event_created, %{id: ^event_id}}, 200
      assert_receive {:generate_attachment_variants, [attachment_id]}, 200
      assert attachment_id == attachment.id
      refute_receive {:event_updated, %{id: ^event_id}}, 200
    end

    test "update_event/2 requests image variant generation for incomplete image attachments" do
      Uploads.subscribe()

      assert {:ok, %Event{} = event} =
               Events.create_event(%{
                 type: "log_entry",
                 body: "initial body",
                 cases: [],
                 attachments: [
                   %{
                     path: "uploads/update-attachment.txt",
                     storage: :local,
                     content_type: "text/plain"
                   }
                 ]
               })

      refute_receive {:generate_attachment_variants, _attachment_ids}, 200

      assert {:ok, %Event{} = updated_event} =
               Events.update_event(event, %{
                 attachments: [
                   %{
                     path: "uploads/update-attachment.png",
                     storage: :local,
                     content_type: "image/png"
                   }
                 ]
               })

      [attachment] = updated_event.attachments
      assert_receive {:generate_attachment_variants, [attachment_id]}, 200
      assert attachment_id == attachment.id
    end

    test "create_or_update_event_from_source_id/1 requests image variant generation" do
      Uploads.subscribe()

      assert {:ok, %Event{} = event} =
               Events.create_or_update_event_from_source_id(%{
                 source_id: "source-#{System.unique_integer([:positive])}",
                 type: "log_entry",
                 body: "body",
                 attachments: [
                   %{
                     path: "uploads/source-event.png",
                     storage: :local,
                     content_type: "image/png"
                   }
                 ]
               })

      [attachment] = event.attachments
      assert_receive {:generate_attachment_variants, [attachment_id]}, 200
      assert attachment_id == attachment.id
    end

    test "create_event/1 does not request image variant generation for non-image attachments" do
      Uploads.subscribe()

      assert {:ok, %Event{}} =
               Events.create_event(%{
                 type: "log_entry",
                 body: nil,
                 cases: [],
                 attachments: [
                   %{
                     path: "uploads/proof.pdf",
                     storage: :local,
                     content_type: "application/pdf"
                   }
                 ]
               })

      refute_receive {:generate_attachment_variants, _attachment_ids}, 200
    end

    test "create_event/1 does not request image variant generation when metadata is complete" do
      Uploads.subscribe()

      complete_variants = %{
        "thumb" => %{"path" => nil, "width" => 320, "height" => 320},
        "medium" => %{"path" => nil, "width" => 800, "height" => 800},
        "large" => %{"path" => nil, "width" => 1600, "height" => 1600}
      }

      assert {:ok, %Event{}} =
               Events.create_event(%{
                 type: "log_entry",
                 body: nil,
                 cases: [],
                 attachments: [
                   %{
                     path: "uploads/already-sized.png",
                     storage: :local,
                     content_type: "image/png",
                     width: 1600,
                     height: 1200,
                     variants: complete_variants
                   }
                 ]
               })

      refute_receive {:generate_attachment_variants, _attachment_ids}, 200
    end

    test "create_event/1 with no data returns error changeset" do
      assert {:error, %Ecto.Changeset{}} = Events.create_event()
    end

    test "create_event/1 requires body when attachments are absent" do
      assert {:error, changeset} =
               Events.create_event(%{
                 type: "log_entry",
                 body: nil,
                 cases: []
               })

      assert "can't be blank" in errors_on(changeset).body
    end

    test "create_event/1 allows empty body when attachments are present" do
      assert {:ok, %Event{} = event} =
               Events.create_event(%{
                 type: "log_entry",
                 body: nil,
                 cases: [],
                 attachments: [
                   %{
                     path: "uploads/proof.pdf",
                     content_type: "application/pdf"
                   }
                 ]
               })

      assert length(event.attachments) == 1
    end

    test "create_event/1 rejects unsafe local attachment paths" do
      assert {:error, changeset} =
               Events.create_event(%{
                 type: "log_entry",
                 body: nil,
                 cases: [],
                 attachments: [
                   %{
                     path: "../../etc/passwd",
                     storage: :local,
                     content_type: "text/plain"
                   }
                 ]
               })

      assert [%{path: ["must stay within uploads storage"]}] = errors_on(changeset).attachments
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
      reloaded_event = Events.get_event!(event.id, false)

      assert reloaded_event.id == event.id
      assert reloaded_event.body == event.body
      assert reloaded_event.title == event.title
      assert reloaded_event.type == event.type
    end

    test "update_event/2 rejects removing the last attachment without a body" do
      event =
        event_fixture(%{
          body: nil,
          attachments: [%{path: "uploads/remove-last.pdf", content_type: "application/pdf"}]
        })

      unloaded_event = Events.get_event!(event.id, false)

      assert {:error, changeset} = Events.update_event(unloaded_event, %{attachments: []})
      assert "can't be blank" in errors_on(changeset).body
      assert length(Events.get_event!(event.id).attachments) == 1
    end

    test "update_event/2 permits removing the last attachment with a body" do
      event =
        event_fixture(%{
          body: nil,
          attachments: [%{path: "uploads/remove-with-body.pdf"}]
        })

      assert {:ok, updated_event} =
               Events.update_event(Events.get_event!(event.id, false), %{
                 body: "The file has been removed",
                 attachments: []
               })

      assert updated_event.attachments == []
      assert Events.get_event!(event.id).attachments == []
    end

    test "update_event/2 permits an empty body while an attachment remains" do
      event =
        event_fixture(%{
          body: nil,
          attachments: [%{path: "uploads/keep-file.pdf"}]
        })

      assert {:ok, updated_event} =
               Events.update_event(Events.get_event!(event.id, false), %{title: "Updated"})

      assert updated_event.body == nil
      assert length(updated_event.attachments) == 1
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

    test "change_event/2 validates attachments on loaded and unloaded events" do
      event =
        event_fixture(%{
          body: nil,
          attachments: [%{path: "uploads/edit-file.pdf"}]
        })

      for current_event <- [event, Events.get_event!(event.id, false)] do
        assert Events.change_event(current_event).valid?

        changeset = Events.change_event(current_event, %{attachments: []})
        assert "can't be blank" in errors_on(changeset).body
      end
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

    test "source update clears omitted optional fields and associations" do
      case_one = case_fixture()

      existing =
        event_fixture(%{
          type: "manual",
          source_id: "snapshot-clear",
          title: "Old title",
          from: "Old sender",
          metadata: %{"old" => true},
          cases: [case_one],
          attachments: [%{path: "uploads/source-old.pdf"}]
        })

      assert {:ok, updated_event} =
               Events.create_or_update_event_from_source_id(%{
                 type: "manual",
                 source_id: "snapshot-clear",
                 body: "New body"
               })

      assert updated_event.id == existing.id
      assert updated_event.title == nil
      assert updated_event.from == nil
      assert updated_event.metadata == nil
      assert updated_event.cases == []
      assert updated_event.attachments == []
    end

    test "source update rolls back when omitted body and attachments would leave an empty event" do
      existing =
        event_fixture(%{
          type: "manual",
          source_id: "snapshot-invalid",
          body: nil,
          attachments: [%{path: "uploads/source-required.pdf"}]
        })

      assert_raise Ecto.InvalidChangesetError, fn ->
        Events.create_or_update_event_from_source_id(%{
          type: "manual",
          source_id: "snapshot-invalid"
        })
      end

      reloaded_event = Events.get_event!(existing.id)
      assert reloaded_event.body == nil
      assert length(reloaded_event.attachments) == 1
    end

    test "source update accepts an attachment without a body" do
      existing = event_fixture(%{type: "manual", source_id: "snapshot-file"})

      assert {:ok, updated_event} =
               Events.create_or_update_event_from_source_id(%{
                 type: "manual",
                 source_id: "snapshot-file",
                 attachments: [%{path: "uploads/source-new.pdf"}]
               })

      assert updated_event.id == existing.id
      assert updated_event.body == nil
      assert length(updated_event.attachments) == 1
    end

    test "source update replaces supplied attachments" do
      existing =
        event_fixture(%{
          type: "manual",
          source_id: "snapshot-replace-file",
          body: nil,
          attachments: [%{path: "uploads/source-before.pdf"}]
        })

      assert {:ok, updated_event} =
               Events.create_or_update_event_from_source_id(%{
                 type: "manual",
                 source_id: "snapshot-replace-file",
                 attachments: [%{path: "uploads/source-after.pdf"}]
               })

      assert updated_event.id == existing.id
      assert Enum.map(updated_event.attachments, & &1.path) == ["uploads/source-after.pdf"]

      assert Enum.map(Events.get_event!(existing.id).attachments, & &1.path) == [
               "uploads/source-after.pdf"
             ]
    end

    test "returns error changeset when required fields are missing" do
      assert_raise Ecto.InvalidChangesetError, fn ->
        Events.create_or_update_event_from_source_id(%{})
      end
    end
  end
end
