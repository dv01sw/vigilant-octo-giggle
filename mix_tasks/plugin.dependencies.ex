defmodule CaseManager.PluginDependencies do
  @moduledoc false

  @lockfile "lib/plugins/.mix.plugins.lock"

  def lockfile, do: @lockfile

  def files do
    Path.wildcard("lib/plugins/*/mix_deps.exs") |> Enum.sort()
  end

  def merge(core_deps, files) do
    initial = Map.new(core_deps, fn dep -> {name!(dep, "core"), {dep, "core"}} end)

    {deps, _seen} =
      Enum.reduce(files, {core_deps, initial}, fn file, {deps, seen} ->
        {declared, _binding} = Code.eval_file(file)
        unless is_list(declared), do: Mix.raise("#{file} must return a list of Mix dependencies")

        Enum.reduce(declared, {deps, seen}, fn dep, {acc, known} ->
          name = name!(dep, file)

          case Map.get(known, name) do
            nil ->
              {acc ++ [dep], Map.put(known, name, {dep, file})}

            {^dep, _} ->
              {acc, known}

            {_other, origin} ->
              Mix.raise("conflicting dependency #{inspect(name)} in #{origin} and #{file}")
          end
        end)
      end)

    deps
  end

  defp name!(dep, _origin)
       when is_tuple(dep) and tuple_size(dep) in [2, 3] and is_atom(elem(dep, 0)),
       do: elem(dep, 0)

  defp name!(dep, origin), do: Mix.raise("invalid Mix dependency in #{origin}: #{inspect(dep)}")
end
