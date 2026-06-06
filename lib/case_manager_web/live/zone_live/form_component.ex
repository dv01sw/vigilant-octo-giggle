defmodule CaseManagerWeb.ZoneLive.FormComponent do
  use CaseManagerWeb, :live_component

  alias CaseManager.Zones

  @impl true
  def render(assigns) do
    ~H"""
    <div>
      <.header>
        {@title}
        <:subtitle>Use this form to manage geographical zones (FIR, SAR, etc).</:subtitle>
      </.header>

      <.simple_form
        for={@form}
        id="zone-form"
        phx-target={@myself}
        phx-change="validate"
        phx-submit="save"
      >
        <.input field={@form[:name]} type="text" label="Name" />
        <.input field={@form[:active]} type="checkbox" label="Active" />
        <.input field={@form[:priority]} type="number" label="Priority" />
        <.input
          field={@form[:type]}
          type="select"
          label="Type of zone"
          placeholder="Other"
          options={Ecto.Enum.values(CaseManager.Zones.Zone, :type)}
        />
        <.input
          field={@form[:primary_contacts]}
          type="textarea"
          label="Primary contacts of the zone (e.g. TO adresses)"
          placeholder="One email per line"
        />
        <.input
          field={@form[:secondary_contacts]}
          type="textarea"
          label="Secondary contacts of the zone (e.g. CC adresses)"
          placeholder="One email per line"
        />
        <.warning>
          The geographical definition of the zone must be in Well-known text format (WKT).
          You can use online tools such as https://wktmap.com/ or https://geojson-to-wkt-converter.onrender.com/ to create, convert and validate them.
        </.warning>
        <.input
          field={@form[:wkt_string]}
          type="textarea"
          label="Well-known text Polygon"
          placeholder="POLYGON ((-64.8 32.3, -65.5 18.3, -80.3 25.2, -64.8 32.3))"
        />
        <:actions>
          <.button phx-disable-with="Saving...">Save Zone</.button>
        </:actions>
      </.simple_form>
    </div>
    """
  end

  @impl true
  def update(%{zone: zone} = assigns, socket) do
    {:ok,
     socket
     |> assign(assigns)
     |> assign_new(:form, fn ->
       to_form(Zones.change_zone(zone))
     end)}
  end

  @impl true
  def handle_event("validate", %{"zone" => zone_params}, socket) do
    changeset = Zones.change_zone(socket.assigns.zone, zone_params)
    {:noreply, assign(socket, form: to_form(changeset, action: :validate))}
  end

  def handle_event("save", %{"zone" => zone_params}, socket) do
    if can_save?(
         socket.assigns.current_scope.user,
         socket.assigns.action,
         CaseManager.Zones.Zone,
         socket.assigns.zone
       ) do
      save_zone(socket, socket.assigns.action, zone_params)
    else
      action_not_allowed(socket, "tried unauthorized save action on Zone")
    end
  end

  defp save_zone(socket, :edit, zone_params) do
    case Zones.update_zone(socket.assigns.zone, zone_params) do
      {:ok, zone} ->
        notify_parent({:saved, zone})

        {:noreply,
         socket
         |> put_flash(:info, "Zone updated successfully")
         |> push_patch(to: socket.assigns.patch)}

      {:error, %Ecto.Changeset{} = changeset} ->
        {:noreply, assign(socket, form: to_form(changeset))}
    end
  end

  defp save_zone(socket, :new, zone_params) do
    case Zones.create_zone(zone_params) do
      {:ok, zone} ->
        notify_parent({:saved, zone})

        {:noreply,
         socket
         |> put_flash(:info, "Zone created successfully")
         |> push_patch(to: socket.assigns.patch)}

      {:error, %Ecto.Changeset{} = changeset} ->
        {:noreply, assign(socket, form: to_form(changeset))}
    end
  end

  defp notify_parent(msg), do: send(self(), {__MODULE__, msg})
end
