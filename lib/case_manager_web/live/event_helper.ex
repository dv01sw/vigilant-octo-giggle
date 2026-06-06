defmodule CaseManagerWeb.EventHelper do
  @moduledoc """
  Helper module for handling event flash messages and count updates.
  """
  use CaseManagerWeb, :live_view
  alias CaseManager.Accounts.User
  alias CaseManager.Events.Event

  @doc """
  Sends a flash message based on event type and user.
  Returns the updated socket with flash message if applicable.
  """
  def send_event_flash(
        socket,
        %Event{type: "log_entry", user: %User{id: user_id} = user},
        current_user_id
      )
      when user_id != current_user_id do
    put_flash(socket, :info, "New log entry added by #{user.name}")
  end

  def send_event_flash(socket, %Event{type: "log_entry"}, _current_user_id) do
    socket
  end

  def send_event_flash(socket, %Event{type: "email"}, _current_user_id) do
    put_flash(socket, :info, "New email received")
  end

  def send_event_flash(socket, _event, _current_user_id), do: socket

  @doc """
  Increases the event count in the socket assigns.
  """
  def increase_event_count(socket) do
    new = socket.assigns.assoc_events_counts + 1
    assign(socket, :assoc_events_counts, new)
  end
end
