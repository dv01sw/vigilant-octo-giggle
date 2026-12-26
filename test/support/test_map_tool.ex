defmodule CaseManager.Plugins.TestMapTool do
  def descriptor do
    %{
      id: "survey",
      action: :survey,
      path: "/live-map/survey",
      source: "survey-data",
      title: "Survey tool",
      icon: "mdi-map",
      button_class: "bg-slate-500",
      form: CaseManager.Plugins.TestMapToolForm,
      module: __MODULE__
    }
  end

  def layers(false), do: [%{id: "survey-line", paint: %{"line-color" => "#111111"}}]
  def layers(true), do: [%{id: "survey-line", paint: %{"line-color" => "#eeeeee"}}]

  def run(%{"geojson" => geojson}), do: {:ok, geojson}
end
