defmodule CaseManager.MailTemplates do
  @moduledoc """
  The MailTemplates context.
  """

  import Ecto.Query, warn: false
  alias CaseManager.Repo
  alias CaseManager.Positions.Position
  alias CaseManager.Cases
  alias CaseManager.Cases.Case
  alias CaseManager.Zones
  alias CaseManager.MailTemplates.MailTemplate

  @doc """
  Returns the list of mail_templates.

  ## Examples

      iex> list_mail_templates()
      [%MailTemplate{}, ...]

  """
  def list_mail_templates do
    Repo.all(MailTemplate)
  end

  @doc """
  Gets a single mail_template.

  Raises `Ecto.NoResultsError` if the Mail template does not exist.

  ## Examples

      iex> get_mail_template!(123)
      %MailTemplate{}

      iex> get_mail_template!(456)
      ** (Ecto.NoResultsError)

  """
  def get_mail_template!(id), do: Repo.get!(MailTemplate, id)

  @doc """
  Returns all active mail templates, ordered by priority (lower is higher).

  ## Examples

      iex> get_active_templates()
      [%MailTemplate{active: true}, ...]
  """
  def get_active_templates() do
    Repo.all(from m in MailTemplate, where: m.active == true, order_by: m.priority)
  end

  @doc """
  Creates a mail_template.

  ## Examples

      iex> create_mail_template(%{field: value})
      {:ok, %MailTemplate{}}

      iex> create_mail_template(%{field: bad_value})
      {:error, %Ecto.Changeset{}}

  """
  def create_mail_template(attrs \\ %{}) do
    %MailTemplate{}
    |> MailTemplate.changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Updates a mail_template.

  ## Examples

      iex> update_mail_template(mail_template, %{field: new_value})
      {:ok, %MailTemplate{}}

      iex> update_mail_template(mail_template, %{field: bad_value})
      {:error, %Ecto.Changeset{}}

  """
  def update_mail_template(%MailTemplate{} = mail_template, attrs) do
    mail_template
    |> MailTemplate.changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Deletes a mail_template.

  ## Examples

      iex> delete_mail_template(mail_template)
      {:ok, %MailTemplate{}}

      iex> delete_mail_template(mail_template)
      {:error, %Ecto.Changeset{}}

  """
  def delete_mail_template(%MailTemplate{} = mail_template) do
    Repo.delete(mail_template)
  end

  @doc """
  Returns an `%Ecto.Changeset{}` for tracking mail_template changes.

  ## Examples

      iex> change_mail_template(mail_template)
      %Ecto.Changeset{data: %MailTemplate{}}

  """
  def change_mail_template(%MailTemplate{} = mail_template, attrs \\ %{}) do
    MailTemplate.changeset(mail_template, attrs)
  end

  @doc """
  Formats a string by replacing placeholders like `{VAR}` with values from bindings.

  ## Examples

      iex> format("Hello {NAME}", %{"NAME" => "World"})
      "Hello World"

  """
  def format(string, bindings) do
    Regex.replace(~r/\{(\w+?)\}/, string, fn _, var ->
      Map.get(bindings, var, "") |> to_string()
    end)
  end

  @doc """
  Generates a mailto link for a given case and mail template.
  It compiles information from the case, its last known position, and geographical zones.

  Returns a mailto link string or `nil` if essential information is missing.

  ## Examples

      iex> get_mailto_link(case, template)
      "mailto:?subject=...&body=...&to=..."

      iex> get_mailto_link(case_without_position, template)
      nil

  """
  def get_mailto_link(%Case{} = case, %MailTemplate{} = template) do
    try do
      unsafe_get_mailto_link(case, template)
    rescue
      _ -> "mailto: ?subject=ERROR&body=CHECK%20TEMPLATE!"
    end
  end

  # credo:disable-for-lines:90 Credo.Check.Refactor.CyclomaticComplexity
  defp unsafe_get_mailto_link(%Case{} = case, %MailTemplate{} = template) do
    with %Position{} = position <- Cases.get_lkp_of_case(case),
         matching_zones <- Zones.get_zones_containing_point(position.pos_geo),
         to <- Zones.get_addresses_for_zones(matching_zones, :to),
         cc <- Zones.get_addresses_for_zones(matching_zones, :cc),
         fir <- get_main_zone(matching_zones, :fir),
         srr <- get_main_zone(matching_zones, :srr) do
      # Prepare variables for substitution
      [dc_id | rest] = String.split(case.name, "/")
      potential_ap_id = List.first(rest)

      dc_id = dc_id |> String.trim()

      ap_id =
        if potential_ap_id && String.trim(potential_ap_id) |> String.starts_with?("AP") do
          potential_ap_id |> String.trim()
        else
          nil
        end

      # Extract short versions (without -YYYY)
      dc_id_short = String.split(dc_id, "-") |> hd()
      ap_id_short = if ap_id, do: String.split(ap_id, "-") |> hd(), else: nil

      lkp = CaseManager.GeoTools.point_to_dms_string(position.pos_geo, seconds: false)

      speed = if position.speed, do: to_string(position.speed) <> " kt", else: "Unknown"

      course = if position.course, do: to_string(position.course) <> " °", else: "Unknown"

      # Engine status
      engine_status =
        if case.boat_number_of_engines_running == 0,
          do: "Engine not running",
          else: ""

      timestamp = position.timestamp

      # Extract time in HH:MMZ format
      time =
        if timestamp do
          pad_int(timestamp.hour) <> ":" <> pad_int(timestamp.minute) <> "Z"
        else
          ""
        end

      colors =
        if case.boat_colors && length(case.boat_colors) > 0 do
          Enum.join(case.boat_colors, ", ")
        else
          ""
        end

      srr_string = if srr, do: "#{srr.name}", else: ""
      fir_string = if fir, do: "(#{fir.name})", else: ""
      boat_type = (case.boat_type || :unknown) |> to_string() |> String.upcase()

      context = %{
        "FIR" => fir_string,
        "SRR" => srr_string,
        "AP_ID" => ap_id,
        "DC_ID" => dc_id,
        "AP_ID_SHORT" => ap_id_short,
        "DC_ID_SHORT" => dc_id_short,
        "TIME" => time,
        "LKP" => lkp,
        "COLORS" => colors,
        "TIMESTAMP" => timestamp,
        "COG" => course,
        "SOG" => speed,
        "ENGINE_STATUS" => engine_status,
        "BOAT_TYPE" => boat_type,
        "POB" => case.pob_total,
        "ZONES" => srr_string <> " " <> fir_string
      }

      subject = template.subject |> format(context) |> URI.encode()
      body = template.body |> format(context) |> URI.encode()

      "mailto: ?subject=#{subject}&body=#{body}&to=#{Enum.join(to, ",")}&cc=#{Enum.join(cc, ",")}"
    else
      nil -> nil
    end
  end

  defp pad_int(int) do
    Integer.to_string(int) |> String.pad_leading(2, "0")
  end

  defp get_main_zone(all_zones, type) do
    all_zones
    |> Enum.sort_by(& &1.priority)
    |> Enum.find(&(&1.type == type))
  end
end
