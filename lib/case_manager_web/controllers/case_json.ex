defmodule CaseManagerWeb.CaseJSON do
  alias CaseManager.Cases.Case
  alias CaseManager.Repo

  @doc """
  Renders a list of cases.
  """
  def index(%{cases: cases}) do
    cases = Repo.preload(cases, Case.get_preload_keys())
    %{data: for(case <- cases, do: data(case))}
  end

  @doc """
  Renders a single case.
  """
  def show(%{case: case}) do
    case = Repo.preload(case, Case.get_preload_keys())
    %{data: data(case)}
  end

  defp data(%Case{} = case) do
    %{
      id: case.id,
      name: case.name,
      notes: case.notes,
      status: case.status,
      occurred_at: case.occurred_at,
      departure_country: case.departure_country,
      departure_place: if(case.departure_place, do: case.departure_place.name),
      departed_at: case.departed_at,
      sar_zone: case.sar_zone,
      phone_number: case.phone_number,
      authorities_alerted: Enum.map(case.actors_authorities, & &1.name),
      authorities_details: case.authorities_details,
      alerted_at: case.alerted_at,
      alerted_by: Enum.map(case.actors_alerted, & &1.name),
      boat_type: case.boat_type,
      boat_notes: case.boat_notes,
      boat_colors: case.boat_colors,
      boat_number_of_engines: case.boat_number_of_engines,
      boat_number_of_engines_running: case.boat_number_of_engines_running,
      boat_attributes: case.boat_attributes,
      pob_total: case.pob_total,
      pob_total_estimated: case.pob_total_estimated,
      pob_men: case.pob_men,
      pob_women: case.pob_women,
      pob_minors: case.pob_minors,
      pob_gender_ambiguous: case.pob_gender_ambiguous,
      pob_medical_cases: case.pob_medical_cases,
      people_dead: case.people_dead,
      people_missing: case.people_missing,
      outcome: case.outcome,
      outcome_actors: Enum.map(case.actors_outcome, & &1.name),
      arrived_at: case.arrived_at,
      arrival_place: if(case.arrival_place, do: case.arrival_place.name),
      disembarked_by: Enum.map(case.actors_disembarked, & &1.name),
      followup_needed: case.followup_needed,
      source: case.source,
      urls: case.urls,
      imported_from: case.imported_from,
      created_at: case.created_at,
      updated_at: case.updated_at,
      positions: for(position <- case.positions, do: CaseManagerWeb.PositionJSON.data(position)),
      events: for(event <- case.events, do: CaseManagerWeb.EventJSON.data(event))
    }
  end
end
