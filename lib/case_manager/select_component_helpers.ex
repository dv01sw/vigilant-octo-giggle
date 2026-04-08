defmodule CaseManager.SelectComponentHelpers do
  @moduledoc """
  Helpers for SelectComponent-related changeset operations and normalization.
  """

  alias CaseManager.Repo
  alias Ecto.Changeset

  @doc """
  Optionally put an association when the params include it.

  Expects either atom or string keys for the association in attrs.
  If present, applies the provided `with:` function to normalize the resource list
  and puts it via Changeset.put_assoc/3.
  """
  def put_assoc_from_form(changeset, assoc, attrs, module) do
    resource = attrs[to_string(assoc)] || attrs[assoc]

    if resource do
      normalized = get_assoc_from_form(module, resource)
      Changeset.put_assoc(changeset, assoc, normalized)
    else
      changeset
    end
  end

  @doc """
  Normalize association params (list or map) into structs or creation maps.

  - Accepts either a list like [%Module{}, %{...}] or a map like %{"0" => %{...}}
  - Keeps existing structs as-is
  - For maps with an id, fetches via Repo.get/2
  - For maps without id or with empty id, returns a creation map like %{name: "..."}
  - Handles empty cases ([], [""]) gracefully
  """
  def get_assoc_from_form(_module, []), do: []
  def get_assoc_from_form(_module, [""]), do: []

  def get_assoc_from_form(module, params) do
    Enum.map(params, fn
      %^module{} = struct ->
        struct

      {_, %^module{} = struct} ->
        struct

      {_, map} when is_map(map) ->
        to_struct_or_creation_map(module, map)

      map when is_map(map) ->
        to_struct_or_creation_map(module, map)
    end)
  end

  defp to_struct_or_creation_map(module, map) do
    case Map.get(map, "id") do
      nil ->
        %{name: map["name"]}

      "" ->
        %{name: map["name"]}

      id ->
        Repo.get(module, to_int(id)) || %{name: map["name"]}
    end
  end

  defp to_int(id) when is_integer(id), do: id

  defp to_int(id) when is_binary(id) do
    case Integer.parse(id) do
      {int, _} -> int
      :error -> 0
    end
  end
end
