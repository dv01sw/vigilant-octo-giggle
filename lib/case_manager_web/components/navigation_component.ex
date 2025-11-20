defmodule CaseManagerWeb.Components.NavigationComponent do
  use CaseManagerWeb, :html

  alias CaseManager.Accounts.User

  def navigation(assigns) do
    ~H"""
    <div class="flex gap-4">
      <%= for item <- nav_items(@current_user) do %>
        <%= if item.type == :link do %>
          <.link href={item.to} class="font-medium hover:text-zinc-300">{item.label}</.link>
        <% else %>
          <div class="relative group">
            <button class="font-medium hover:text-zinc-300 flex items-center focus:outline-none">
              {item.label}
              <svg
                class="w-4 h-4 ml-1 transition-transform duration-200 group-hover:rotate-180"
                fill="none"
                stroke="currentColor"
                viewBox="0 0 24 24"
              >
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M19 9l-7 7-7-7"
                >
                </path>
              </svg>
            </button>
            <div class="absolute right-0 mt-2 w-48 bg-indigo-600 dark:bg-indigo-800 rounded-md shadow-lg opacity-0 invisible group-hover:opacity-100 group-hover:visible transition-all duration-200 transform group-hover:translate-y-0 translate-y-1 z-100 border border-indigo-500 dark:border-indigo-700">
              <%= for {sub_item, index} <- Enum.with_index(item.items) do %>
                <% rounded_class =
                  cond do
                    length(item.items) == 1 -> "rounded-md"
                    index == 0 -> "rounded-t-md"
                    index == length(item.items) - 1 -> "rounded-b-md"
                    true -> ""
                  end %>
                <.link
                  href={sub_item.to}
                  class={"block px-4 py-2 text-sm text-white hover:bg-indigo-500 dark:hover:bg-indigo-700 #{rounded_class}"}
                >
                  {sub_item.label}
                </.link>
              <% end %>
            </div>
          </div>
        <% end %>
      <% end %>
    </div>
    <ul class="relative z-10 flex items-center gap-4 justify-end">
      <%= if @current_user.role != :map_only do %>
        <li>
          <span class="text-[0.8125rem] leading-6">{@current_user.name}</span>
        </li>
        <li>
          <.link
            href={~p"/users/settings"}
            class="text-[0.8125rem] font-medium leading-6 hover:text-zinc-300"
          >
            Settings
          </.link>
        </li>
      <% end %>
      <li>
        <.link
          href={~p"/users/log_out"}
          method="delete"
          class="text-[0.8125rem] font-medium leading-6 hover:text-zinc-300"
        >
          Log out
        </.link>
      </li>
    </ul>
    """
  end

  def nav_items(%User{role: :admin}) do
    open_cases() ++
      all_cases() ++
      places_actors() ++
      [
        %{type: :link, label: "Live Map", to: ~p"/live-map"},
        %{
          type: :group,
          label: "Advanced",
          items: [
            %{type: :link, label: "Users", to: ~p"/users"},
            %{type: :link, label: "Zones", to: ~p"/zones"},
            %{type: :link, label: "Mail Templates", to: ~p"/mail_templates"},
            %{type: :link, label: "Tags", to: ~p"/tags"}
          ]
        }
      ]
  end

  def nav_items(%User{role: :documentation}) do
    all_cases() ++
      places_actors() ++
      [
        %{type: :link, label: "Live Map", to: ~p"/live-map"},
        %{
          type: :group,
          label: "Advanced",
          items: [
            %{type: :link, label: "Zones", to: ~p"/zones"},
            %{type: :link, label: "Mail Templates", to: ~p"/mail_templates"},
            %{type: :link, label: "Tags", to: ~p"/tags"}
          ]
        }
      ]
  end

  def nav_items(%User{role: role})
      when role in [:user, :readonly] do
    open_cases() ++
      all_cases() ++
      places_actors() ++
      [
        %{type: :link, label: "Live Map", to: ~p"/live-map"}
      ]
  end

  def nav_items(%User{role: role})
      when role in [:ops, :ops_admin] do
    open_cases() ++
      places_actors() ++
      [
        %{type: :link, label: "Live Map", to: ~p"/live-map"},
        %{
          type: :group,
          label: "Advanced",
          items: [
            %{type: :link, label: "All Cases", to: ~p"/cases"},
            %{type: :link, label: "Zones", to: ~p"/zones"},
            %{type: :link, label: "Mail Templates", to: ~p"/mail_templates"},
            %{type: :link, label: "Tags", to: ~p"/tags"}
          ]
        }
      ]
  end

  def nav_items(%User{role: :map_only}) do
    [
      %{type: :link, label: "Live Map", to: ~p"/live-map"}
    ]
  end

  defp open_cases do
    [
      %{type: :link, label: "Open Cases", to: ~p"/dashboard"}
    ]
  end

  defp all_cases do
    [
      %{type: :link, label: "Cases", to: ~p"/cases"}
    ]
  end

  defp places_actors do
    [
      %{type: :link, label: "Places", to: ~p"/places"},
      %{type: :link, label: "Actors", to: ~p"/actors"}
    ]
  end
end
