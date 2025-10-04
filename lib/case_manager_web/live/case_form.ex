defmodule CaseManagerWeb.CaseForm do
  require Logger

  use CaseManagerWeb, :live_component

  alias CaseManager.Cases
  import CaseManager.Cases.CaseNameTools

  @impl true
  def render(assigns) do
    ~H"""
    <div class="">
      <%= if assigns[:flash_copy] && @flash_copy["info"] do %>
        <div
          id="loader"
          class="fixed inset-0 flex items-center justify-center z-1  text-4xl font-bold "
          style="animation: fadeOut 700ms 100ms forwards, hide 800ms 1ms forwards;"
        >
          <div class="p-5 rounded-lg bg-gray-800 bg-opacity-75 text-white">Opening next Case...</div>
        </div>
      <% end %>

      <.header>
        {@title}
        <:subtitle :if={assigns[:subtitle]}>{@subtitle}</:subtitle>
        <:actions>
          <%= if @case && @case.id do %>
            <.button
              type="button"
              phx-click="delete"
              phx-target={@myself}
              data-confirm="Are you sure you want to delete this case?"
              class="!bg-red-600 !hover:bg-red-700 text-white font-semibold py-2 px-3 rounded-lg text-sm"
            >
              Delete Case
            </.button>
          <% end %>
        </:actions>
      </.header>

      <.simple_form
        for={@form}
        id="case-form"
        phx-target={@myself}
        phx-change="validate"
        phx-submit="save"
        class="pb-4 pr-4"
      >
        <%= if assigns[:imported_case] do %>
          <.input field={@form[:imported_id]} type="hidden" value={@imported_case.id} />
        <% end %>
        <h1 class="dark:text-indigo-300 text-indigo-600 pt-8 font-semibold">Base data</h1>
        <.input
          field={@form[:name]}
          type="text"
          label="Identifier"
          placeholder={"Example: " <> (valid_case_prefixes() |> List.first()) <> "0001-2024"}
          force_validate={@validate_now}
        />
        <.input
          field={@form[:notes]}
          class="h-48"
          type="textarea"
          label="Notes"
          force_validate={@validate_now}
        />

        <.input
          field={@form[:status]}
          type="select"
          label="Status"
          options={Ecto.Enum.values(CaseManager.Cases.Case, :status)}
        />
        <.input
          field={@form[:occurred_at]}
          type="datetime-local"
          label="Occurred at"
          force_validate={@validate_now}
        />

        <h1 class="dark:text-indigo-300 text-indigo-600 pt-8 font-semibold">Departure</h1>

        <.imported_case_hint assigns={assigns} key={:departure_string} field_name="Departure place" />
        <.input
          field={@form[:departure_id]}
          type="select"
          label="Departure Place"
          prompt="Select departure place"
          options={CaseManager.Places.get_places_for_select(:departure)}
        />
        <%= if !Ecto.Changeset.get_field(@form.source, :departure_id) do %>
          <.input
            field={@form[:departure_country]}
            type="select"
            label="Departure Country"
            options={CaseManager.Places.valid_departure_countries()}
            force_validate={@validate_now}
          />
        <% end %>
        <.input
          field={@form[:departed_at]}
          type="datetime-local"
          label="Time of Departure"
          force_validate={@validate_now}
        />

        <div class={[
          Ecto.Changeset.get_field(@form.source, :sar_zone) == :unknown &&
            Ecto.Changeset.get_field(@form.source, :departure_id) && "hidden"
        ]}>
          <.input
            field={@form[:sar_zone]}
            type="select"
            label="SAR Zone"
            options={Ecto.Enum.values(CaseManager.Cases.Case, :sar_zone)}
          />
        </div>
        <div class="flex between items-baseline justify-between">
          <h1 class="dark:text-indigo-300 text-indigo-600 pt-8 font-semibold grow">Positions</h1>
          <button
            type="button"
            name="case[positions_sort][]"
            value="new"
            phx-click={JS.dispatch("change")}
            class={[
              "phx-submit-loading:opacity-75 rounded-lg bg-emerald-600 hover:dark:bg-emerald-700 w-9 h-9 py-1 px-2",
              "text-sm font-semibold leading-5 text-white active:text-white/80"
            ]}
          >
            <.icon name="hero-plus-circle" class="w-5 h-5 text-white" />
          </button>
        </div>
        <.inputs_for :let={ef} field={@form[:positions]}>
          <div class="break-inside-avoid-column flex flex-row gap-4">
            <input type="hidden" name="case[positions_sort][]" value={ef.index} />
            <.input
              type="text"
              field={ef[:short_code]}
              placeholder="DEG MIN (SEC) / DEG MIN (SEC)"
              wrapper_class="flex-grow"
            />
            <.input type="datetime-local" field={ef[:timestamp]} wrapper_class="flex-grow" />
            <button
              type="button"
              name="case[positions_drop][]"
              value={ef.index}
              class="w-9 h-9 mt-2 bg-rose-600 hover:bg-rose-700 rounded-lg py-1 px-2"
              phx-click={JS.dispatch("change")}
              data-confirm="Are you sure to delete this position?"
            >
              <.icon name="hero-trash" class="w-5 h-5 text-white" />
            </button>
          </div>
        </.inputs_for>

        <input type="hidden" name="case[positions_drop][]" />

        <h1 class="dark:text-indigo-300 text-indigo-600 pt-8 font-semibold">Involved parties</h1>
        <.input
          field={@form[:phone_number]}
          type="text"
          label="Phone number"
          force_validate={@validate_now}
        />

        <.imported_case_hint
          assigns={assigns}
          key={:actors_authorities_string}
          field_name="Authorities alerted"
        />
        <.live_component
          module={CaseManagerWeb.Components.ActorSelectComponent}
          id="actors_authorities"
          form={@form}
          phx-target={@myself}
          field_name={:actors_authorities}
          label="Authorities alerted"
          placeholder="Add authorities..."
        />
        <.input
          field={@form[:authorities_details]}
          type="text"
          label="Details about contact w/ authorities"
        />
        <.imported_case_hint
          assigns={assigns}
          key={:actors_alerted_string}
          field_name="Alerted by whom"
        />
        <.live_component
          module={CaseManagerWeb.Components.ActorSelectComponent}
          id="actors_alerted"
          form={@form}
          phx-target={@myself}
          field_name={:actors_alerted}
          label="Alerted by whom"
          placeholder="Add alerting actor..."
        />

        <.imported_case_hint assigns={assigns} key={:actors_other_string} field_name="Other actors" />
        <.live_component
          module={CaseManagerWeb.Components.ActorSelectComponent}
          id="actors_other"
          form={@form}
          phx-target={@myself}
          field_name={:actors_other}
          label="Other actors (non outcome)"
          placeholder="Add other actors (no need to add outcome actors again)..."
        />

        <.input field={@form[:alerted_at]} type="datetime-local" label="Time of first alert" />

        <h1 class="dark:text-indigo-300 text-indigo-600 pt-8 font-semibold">The boat</h1>
        <.input
          field={@form[:boat_type]}
          type="select"
          label="Boat Type"
          options={Ecto.Enum.values(CaseManager.Cases.Case, :boat_type)}
          add_invalid_options={true}
        />
        <.input
          field={@form[:boat_notes]}
          type="textarea"
          label="Boat Notes"
          force_validate={@validate_now}
        />
        <.live_component
          module={CaseManagerWeb.Components.MultiSelectComponent}
          id="boat_colors"
          form={@form}
          field_name={:boat_colors}
          label="Boat Colors"
          placeholder="Add colors..."
          all_values={
            Enum.map(Ecto.Enum.values(CaseManager.Cases.Case, :boat_colors), &Atom.to_string/1)
          }
          color_function={&color_for_boat/1}
        />
        <.input
          field={@form[:boat_condition]}
          type="text"
          label="Boat Condition"
          force_validate={@validate_now}
        />

        <div class="flex gap-4 flex-row flex-wrap">
          <.input
            field={@form[:boat_number_of_engines]}
            type="number"
            label="Total Number of Engines"
            wrapper_class="flex flex-row items-baseline gap-4 break-inside-avoid  w-2/5 flex-grow"
            force_validate={@validate_now}
          />
          <.input
            field={@form[:boat_number_of_engines_running]}
            type="number"
            label="Number of Running Engines"
            min="0"
            wrapper_class="flex flex-row items-baseline gap-4 break-inside-avoid  w-2/5 flex-grow"
            force_validate={@validate_now}
          />
        </div>

        <h1 class="dark:text-indigo-300 text-indigo-600 pt-8 font-semibold">People on Board</h1>
        <div class="flex gap-4 flex-row flex-wrap">
          <.input
            field={@form[:pob_total]}
            type="number"
            label="Total"
            wrapper_class="w-2/5 flex-grow"
            force_validate={true}
          />
          <.input
            field={@form[:pob_men]}
            type="number"
            label="Men"
            wrapper_class="w-2/5 flex-grow"
            force_validate={true}
          />
          <.input
            field={@form[:pob_women]}
            type="number"
            label="Women"
            wrapper_class="w-2/5 flex-grow"
            force_validate={true}
          />
          <.input
            field={@form[:pob_minors]}
            type="number"
            label="Minors"
            wrapper_class="w-2/5 flex-grow"
            force_validate={true}
          />
          <.imported_case_hint
            assigns={assigns}
            key={:pob_gender_ambiguous_string}
            field_name="Gender ambigous"
          />
          <.input
            field={@form[:pob_gender_ambiguous]}
            type="number"
            label="Gender ambigous"
            wrapper_class="w-2/5 flex-grow"
            force_validate={true}
          />
          <.input
            field={@form[:pob_medical_cases]}
            type="number"
            label="Medical Cases"
            wrapper_class="w-2/5 flex-grow"
            force_validate={true}
          />
          <.input
            field={@form[:people_dead]}
            type="number"
            label="Dead"
            wrapper_class="w-2/5 flex-grow"
            force_validate={true}
          />
          <.input
            field={@form[:people_missing]}
            type="number"
            label="Missing"
            wrapper_class="w-2/5 flex-grow"
            force_validate={true}
          />
        </div>
        <h2 class="dark:text-indigo-300 text-indigo-600 pt-4 font-semibold">
          Nationalities on Board
        </h2>
        <.imported_case_hint assigns={assigns} key={:pob_per_nationality} field_name="Nationalities" />
        <div id="nationalities-container">
          <details>
            <summary class="text-sm pb-2">
              <.nationalities_summary
                nationalities={Ecto.Changeset.get_field(@form.source, :nationalities)}
                use_bold={true}
              />
            </summary>
            <.inputs_for :let={f_nat} field={@form[:nationalities]}>
              <div class="flex items-center space-x-2 mb-2" id={"nationality-#{f_nat.index}"}>
                <.input
                  field={f_nat[:country]}
                  type="select"
                  options={CaseManager.CountryCodes.get_country_codes()}
                  add_invalid_options={true}
                />
                <.input
                  field={f_nat[:count]}
                  type="number"
                  min="0"
                  placeholder="Leave empty if unknown"
                />
                <button
                  type="button"
                  name="case[nationalities_drop][]"
                  value={f_nat.index}
                  class="w-9 h-9 mt-2 bg-rose-600 hover:bg-rose-700 rounded-lg py-1 px-2"
                  phx-click={JS.dispatch("change")}
                >
                  <.icon name="hero-trash" class="w-5 h-5 text-white" />
                </button>
              </div>
            </.inputs_for>
            <button
              type="button"
              name="case[nationalities_sort][]"
              value="new"
              phx-click={JS.dispatch("change")}
              class={[
                "phx-submit-loading:opacity-75 rounded-lg bg-emerald-600 hover:dark:bg-emerald-700  py-2 px-3",
                "text-sm font-semibold leading-5 text-white active:text-white/80"
              ]}
            >
              Add Nationality
            </button>
            <input type="hidden" name="case[nationalities_drop][]" />
          </details>
        </div>

        <div class="flex between items-baseline justify-between">
          <h2 class="dark:text-indigo-300 text-indigo-600 pt-4 font-semibold">
            Individual Passengers
          </h2>
          <button
            type="button"
            name="case[passengers_sort][]"
            value="new"
            phx-click={JS.dispatch("change")}
            class={[
              "phx-submit-loading:opacity-75 rounded-lg bg-emerald-600 hover:dark:bg-emerald-700 w-9 h-9 py-1 px-2",
              "text-sm font-semibold leading-5 text-white active:text-white/80"
            ]}
          >
            <.icon name="hero-plus-circle" class="w-5 h-5 text-white" />
          </button>
        </div>
        <.inputs_for :let={ef} field={@form[:passengers]}>
          <div class="break-inside-avoid-column flex flex-row gap-4">
            <input type="hidden" name="case[passengers_sort][]" value={ef.index} />
            <.input
              type="text"
              field={ef[:name]}
              placeholder="Name of person"
              wrapper_class="flex-grow"
            />
            <.input
              type="textarea"
              field={ef[:description]}
              wrapper_class="flex-grow"
              placeholder="Details of the person"
            />
            <button
              type="button"
              name="case[passengers_drop][]"
              value={ef.index}
              class="w-9 h-9 mt-2 bg-rose-600 hover:bg-rose-700 rounded-lg py-1 px-2"
              phx-click={JS.dispatch("change")}
              data-confirm="Are you sure to delete this passenger?"
            >
              <.icon name="hero-trash" class="w-5 h-5 text-white" />
            </button>
          </div>
        </.inputs_for>

        <h1 class="dark:text-indigo-300 text-indigo-600 pt-8 font-semibold">Outcome</h1>
        <.input
          field={@form[:outcome]}
          type="select"
          label="Outcome"
          options={Ecto.Enum.values(CaseManager.Cases.Case, :outcome)}
          add_invalid_options={true}
        />

        <.input field={@form[:arrived_at]} type="datetime-local" label="Time of Arrival" />

        <.imported_case_hint assigns={assigns} key={:arrival_string} field_name="Arrival place" />
        <.input
          field={@form[:arrival_id]}
          type="select"
          label="Arrival Place"
          prompt="Select arrival place"
          options={CaseManager.Places.get_places_for_select(:arrival)}
        />

        <%= if !Ecto.Changeset.get_field(@form.source, :arrival_id) do %>
          <.input
            field={@form[:arrival_country]}
            type="select"
            label="Arrival Country"
            prompt="Select arrival country"
            options={CaseManager.Places.valid_arrival_countries()}
            force_validate={@validate_now}
          />
        <% end %>
        <%= if !Ecto.Changeset.get_field(@form.source, :arrival_id) do %>
          <.warning :if={Ecto.Changeset.get_field(@form.source, :place_of_arrival)}>
            Please use this field only for cases with multiple arrival ports. If this case has only one arrival port, please select it above and clear this field.
          </.warning>
          <.input field={@form[:place_of_arrival]} type="text" label="Multiple Arrival Places" />
        <% end %>
        <.imported_case_hint
          assigns={assigns}
          key={:actors_disembarked_string}
          field_name="Disembarkation actors"
        />
        <.live_component
          module={CaseManagerWeb.Components.ActorSelectComponent}
          id="actors_disembarked"
          form={@form}
          phx-target={@myself}
          field_name={:actors_disembarked}
          label="Disembarked by"
          placeholder="Add disembarked actor..."
        />
        <.imported_case_hint
          assigns={assigns}
          key={:actors_outcome_string}
          field_name="Outcome actors"
        />
        <.live_component
          module={CaseManagerWeb.Components.ActorSelectComponent}
          id="actors_outcome"
          form={@form}
          phx-target={@myself}
          field_name={:actors_outcome}
          label="Outcome actors"
          placeholder="Add outcome actor..."
        />
        <.imported_case_hint assigns={assigns} key={:actors_assisted_string} field_name="Assisted by" />
        <.live_component
          module={CaseManagerWeb.Components.ActorSelectComponent}
          id="actors_assisted"
          form={@form}
          phx-target={@myself}
          field_name={:actors_assisted}
          label="Assisted by"
          placeholder="Add assisting actor..."
        />

        <.input
          field={@form[:followup_needed]}
          type="checkbox"
          label="Followup needed"
          force_validate={@validate_now}
        />

        <h1 class="dark:text-indigo-300 text-indigo-600 pt-8 font-semibold">Meta</h1>
        <.input
          field={@form[:urls]}
          type="textarea"
          label="URLs"
          force_validate={@validate_now}
          placeholder="Add one link per line"
        />
        <.input
          field={@form[:internal_url]}
          type="text"
          label="Internal Chat URL"
          force_validate={@validate_now}
          placeholder="Add Mattermost link"
        />

        <%= if !@case.id do %>
          <.input
            field={@form[:imported_from]}
            type="hidden"
            value={
              if assigns[:imported_from] do
                assigns[:imported_from]
              else
                "cm-form"
              end
            }
          />
        <% end %>

        <:actions>
          <.button phx-disable-with="Saving...">Save Case</.button>
        </:actions>
      </.simple_form>
    </div>
    """
  end

  @impl true
  # This function applies a pregenerated changeset (from validate.ex) to the form
  def update(
        %{changeset: changeset, action: :import} = assigns,
        socket
      ) do
    {:ok,
     socket
     |> assign(assigns)
     |> assign_new(:form, fn ->
       to_form(changeset, action: :validate)
     end)}
  end

  @impl true
  # This function applies a pregenerated changeset (from validate.ex) to the form
  def update(
        %{changeset: changeset, action: :check} = assigns,
        socket
      ) do
    {:ok,
     socket
     |> assign(assigns)
     |> assign_new(:form, fn ->
       to_form(changeset, action: :validate)
     end)}
  end

  @impl true
  def update(%{case: case} = assigns, socket) do
    changeset = Cases.change_case(case)

    # If there are already changes and put another user has published other changes,
    # reapply the current changeset on to the new case.
    changeset =
      if socket.assigns[:form] do
        existing_changes = socket.assigns.form.source.changes
        Cases.change_case(case, existing_changes)
      else
        changeset
      end

    {:ok,
     socket
     |> assign(assigns)
     |> assign_form(changeset)}
  end

  @impl true
  def update(%{form: %Phoenix.HTML.Form{} = form} = assigns, socket) do
    {:ok,
     socket
     |> assign(assigns)
     |> assign(:form, form)}
  end

  @impl true
  def handle_event("validate", %{"case" => case_params}, socket) do
    changeset =
      Cases.change_case(socket.assigns.case, case_params)

    {:noreply, assign(socket, form: to_form(changeset, action: :validate))}
  end

  def handle_event("save", %{"case" => case_params}, socket) do
    CaseManagerWeb.UserLive.Auth.run_if_user_can_write(socket, Cases.Case, fn ->
      save_case(socket, socket.assigns.action, case_params)
    end)
  end

  def handle_event("delete", _params, socket) do
    CaseManagerWeb.UserLive.Auth.run_if_user_can_write(socket, Cases.Case, fn ->
      case = socket.assigns.case
      next_url = Map.get(socket.assigns, :patch, "/cases")

      case Cases.delete_case(case) do
        {:ok, _} ->
          {:noreply,
           socket
           |> put_flash(:info, "Case deleted successfully")
           |> push_navigate(to: next_url)}

        _ ->
          {:noreply, socket |> put_flash(:error, "Error deleting case")}
      end
    end)
  end

  defp save_case(socket, :edit, case_params) do
    case Cases.update_case(socket.assigns.case, case_params) do
      {:ok, case} ->
        notify_parent({:saved, case})

        {:noreply,
         socket
         |> put_flash(:info, "Case updated successfully")
         |> push_navigate(to: socket.assigns.patch)}

      {:error, %Ecto.Changeset{} = changeset} ->
        Logger.error("Error updating case: #{inspect(changeset.errors)}", context: changeset)

        {:noreply,
         socket
         |> assign(:form, to_form(changeset, action: :validate))}
    end
  end

  defp save_case(socket, :new, case_params) do
    case Cases.create_case(case_params) do
      {:ok, case} ->
        notify_parent({:saved, case})

        {:noreply,
         socket
         |> put_flash(:info, "Case created successfully")
         |> push_patch(to: socket.assigns.patch)}

      {:error, %Ecto.Changeset{} = changeset} ->
        {:noreply, assign_form(socket, changeset)}
    end
  end

  defp save_case(socket, :check, case_params) do
    case Cases.update_case(socket.assigns.case, case_params) do
      {:ok, case} ->
        notify_parent({:saved, case})

        {:noreply,
         socket
         |> put_flash(:info, "Case validated successfully")
         |> push_navigate(to: socket.assigns.patch)}

      {:error, %Ecto.Changeset{} = changeset} ->
        Logger.error("Error updating case: #{inspect(changeset.errors)}", context: changeset)

        {:noreply,
         socket
         |> assign(:form, to_form(changeset, action: :validate))}
    end
  end

  defp assign_form(socket, %Ecto.Changeset{} = changeset) do
    assign(socket, :form, to_form(changeset))
  end

  defp notify_parent(msg), do: send(self(), {__MODULE__, msg})

  def color_for_boat(color) when is_atom(color), do: color
  def color_for_boat(color) when is_binary(color), do: String.to_existing_atom(color)
end
