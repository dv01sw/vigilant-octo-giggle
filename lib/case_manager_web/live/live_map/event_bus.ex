defmodule CaseManagerWeb.LiveMap.EventBus do
  @moduledoc """
  Helpers for the LiveMap components.
  """

  alias Phoenix.LiveView.JS

  @doc """
  Dispatches an event to the custom JS eventBus.

  ## Examples

      phx-click={dispatch("window:open", %{id: "settings"})}
      phx-click={JS.hide(to: "#modal") |> dispatch("window:close", %{id: "settings"})}
  """
  def dispatch(%JS{} = js, type, detail, opts) do
    opts =
      opts
      |> Keyword.put_new(:to, "body")
      |> Keyword.put(:detail, Map.put(detail, :type, type))

    JS.dispatch(js, "eventbus", opts)
  end

  def dispatch(type, detail, opts) when is_binary(type) do
    dispatch(%JS{}, type, detail, opts)
  end

  def dispatch(%JS{} = js, type, detail) do
    dispatch(js, type, detail, [])
  end

  def dispatch(type, detail) when is_binary(type) do
    dispatch(%JS{}, type, detail, [])
  end

  def dispatch(%JS{} = js, type) do
    dispatch(js, type, %{}, [])
  end

  def dispatch(type) when is_binary(type) do
    dispatch(%JS{}, type, %{}, [])
  end
end
