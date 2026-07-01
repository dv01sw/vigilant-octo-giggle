defmodule Mix.Tasks.Admin do
  @moduledoc "Runs CaseManager administration commands in development."
  use Mix.Task

  @shortdoc "Runs administration commands"

  @impl Mix.Task
  def run(args) do
    Mix.Task.run("app.start")

    case CaseManager.AdminCLI.run(args) do
      {:ok, message} ->
        Mix.shell().info(message)

      {:error, message} ->
        Mix.raise(message)
    end
  end
end
