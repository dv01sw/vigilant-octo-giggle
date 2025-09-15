defmodule CaseManagerWeb.PositionJSON do
  alias CaseManager.Positions.Position

  @doc """
  Renders a list of case_positions.
  """
  def index(%{case_positions: case_positions}) do
    %{data: for(position <- case_positions, do: data(position))}
  end

  @doc """
  Renders a single position.
  """
  def show(%{position: position}) do
    %{data: data(position)}
  end

  def data(%Position{} = position) do
    heading = if position.heading, do: Decimal.to_float(position.heading), else: nil
    course = if position.course, do: Decimal.to_float(position.course), else: nil
    speed = if position.speed, do: Decimal.to_float(position.speed), else: nil

    %{
      id: position.id,
      timestamp: position.timestamp,
      lat: elem(position.pos_geo.coordinates, 1),
      lon: elem(position.pos_geo.coordinates, 0),
      heading: heading,
      course: course,
      speed: speed,
      source: position.source,
      case_id: position.case_id
    }
  end
end
