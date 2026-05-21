defmodule CaseManager.EventsPubSubTest do
  use CaseManager.DataCase, async: false

  alias CaseManager.Events
  alias CaseManager.Events.Event

  import Mock

  describe "event attachment variant dispatch" do
    test "create_event/1 emits upload variant generation for image attachments" do
      parent = self()

      with_mock Phoenix.PubSub,
        broadcast: fn pubsub, topic, message ->
          send(parent, {:pubsub_broadcast, pubsub, topic, message})
          :ok
        end do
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

        [attachment] = event.attachments

        assert_receive {:pubsub_broadcast, CaseManager.PubSub, "uploads",
                        {:generate_attachment_variants, [attachment_id]}},
                       200

        assert attachment_id == attachment.id
      end
    end

    test "update_event/2 requests image variant generation for incomplete image attachments" do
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

      parent = self()

      with_mock Phoenix.PubSub,
        broadcast: fn pubsub, topic, message ->
          send(parent, {:pubsub_broadcast, pubsub, topic, message})
          :ok
        end do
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

        assert_receive {:pubsub_broadcast, CaseManager.PubSub, "uploads",
                        {:generate_attachment_variants, [attachment_id]}},
                       200

        assert attachment_id == attachment.id
      end
    end

    test "create_or_update_event_from_source_id/1 requests image variant generation" do
      parent = self()

      with_mock Phoenix.PubSub,
        broadcast: fn pubsub, topic, message ->
          send(parent, {:pubsub_broadcast, pubsub, topic, message})
          :ok
        end do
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

        assert_receive {:pubsub_broadcast, CaseManager.PubSub, "uploads",
                        {:generate_attachment_variants, [attachment_id]}},
                       200

        assert attachment_id == attachment.id
      end
    end

    test "create_event/1 does not request image variant generation for non-image attachments" do
      parent = self()

      with_mock Phoenix.PubSub,
        broadcast: fn pubsub, topic, message ->
          send(parent, {:pubsub_broadcast, pubsub, topic, message})
          :ok
        end do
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

        refute_receive {:pubsub_broadcast, CaseManager.PubSub, "uploads",
                        {:generate_attachment_variants, _attachment_ids}},
                       200
      end
    end

    test "create_event/1 does not request image variant generation when metadata is complete" do
      complete_variants = %{
        "thumb" => %{"path" => nil, "width" => 320, "height" => 320},
        "medium" => %{"path" => nil, "width" => 800, "height" => 800},
        "large" => %{"path" => nil, "width" => 1600, "height" => 1600}
      }

      parent = self()

      with_mock Phoenix.PubSub,
        broadcast: fn pubsub, topic, message ->
          send(parent, {:pubsub_broadcast, pubsub, topic, message})
          :ok
        end do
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

        refute_receive {:pubsub_broadcast, CaseManager.PubSub, "uploads",
                        {:generate_attachment_variants, _attachment_ids}},
                       200
      end
    end
  end
end
