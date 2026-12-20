defmodule CaseManagerWeb.Components.NavigationComponent do
  use CaseManagerWeb, :html

  alias CaseManager.Accounts.User
  import CaseManagerWeb.ExtendedComponents

  attr :current_scope, :map, required: true
  attr :variant, :atom, default: nil

  def navigation(assigns) do
    ~H"""
    <nav class="flex items-center gap-4 grow" tabindex="-1">
      <ul class="menu menu-horizontal py-1 px-1 text-base items-center hidden md:flex">
        <%= for item <- nav_items(@current_scope.user, @variant) do %>
          <%= if item.type == :link do %>
            <li>
              <.link
                href={item.to}
                class="font-medium focus-visible:text-inherit! focus-visible:ring-2"
              >
                {item.label}
              </.link>
            </li>
          <% else %>
            <.dropdown items={item.items}>
              <:label>{item.label}</:label>
            </.dropdown>
          <% end %>
        <% end %>
      </ul>
      <ul class="ml-auto flex items-center gap-2 ">
        <.theme_toggle />
        <%= if @current_scope.user.role != :map_only do %>
          <.dropdown
            chevron={false}
            items={[
              %{label: "Profile", to: ~p"/users/profile"},
              %{label: "Settings", to: ~p"/users/settings"},
              %{label: "Log out", to: ~p"/users/log-out", method: :delete}
            ]}
            class="dropdown-end ml-2 hidden md:block"
            aria-label="User Menu"
          >
            <:label>
              <.avatar color={@current_scope.user.color} />
            </:label>
          </.dropdown>
        <% else %>
          <.link
            href={~p"/users/log-out"}
            method="delete"
            class="text-[0.8125rem] font-medium leading-6 hover:text-zinc-300"
          >
            Log out
          </.link>
        <% end %>
      </ul>
      <div class="flex items-center md:hidden">
        <button
          type="button"
          class="btn btn-ghost btn-circle focus-visible:ring-2  p-0"
          phx-click={JS.show(to: "#mobile-overlay")}
        >
          <span class="sr-only">Toggle theme</span>
          <.icon name="hero-bars-3" class="w-7 h-7" />
        </button>
      </div>

      <div
        id="mobile-overlay"
        class="fixed inset-0 bg-base-100 text-base-content h-screen w-screen flex flex-col items-center justify-center text-center text-2xl  z-100 hidden"
        phx-click={JS.hide(to: "#mobile-overlay")}
        phx-window-keydown={JS.hide(to: "#mobile-overlay")}
        phx-key="escape"
      >
        <div
          class="flex flex-col h-full items-center justify-center space-y-3 mx-4"
          phx-click-away={JS.hide(to: "#mobile-overlay")}
        >
          <%= for item <- mobile_nav_items(@current_scope.user, @variant) do %>
            <%= if item.type == :link do %>
              <.link
                href={item.to}
                method={Map.get(item, :method, :get)}
                class="font-medium hover:text-zinc-600 dark:hover:text-zinc-300"
                phx-click={JS.hide(to: "#mobile-overlay")}
              >
                {item.label}
              </.link>
            <% else %>
              <div class="font-medium mb-0.5">
                {item.label}
              </div>
              <div class="flex flex-wrap space-x-2 justify-center max-w-[12rem]">
                <%= for sub_item <- item.items do %>
                  <.link
                    href={sub_item.to}
                    method={Map.get(sub_item, :method, :get)}
                    class="text-lg hover:text-zinc-600 dark:hover:text-zinc-300"
                    phx-click={JS.hide(to: "#mobile-overlay")}
                  >
                    {sub_item.label}
                  </.link>
                <% end %>
              </div>
            <% end %>
          <% end %>
          <button
            type="button"
            class="cursor-pointer mt-8 hover:text-zinc-600 dark:hover:text-zinc-300 text-xl"
            phx-click={JS.hide(to: "#mobile-overlay")}
          >
            <.icon name="hero-x-mark" /> Close
          </button>
        </div>
      </div>
    </nav>
    """
  end

  def nav_items(user, variant \\ nil) do
    plugin_items = CaseManager.Plugins.nav_items(user, variant)
    {advanced, top_level} = Enum.split_with(plugin_items, &(Map.get(&1, :placement) == :advanced))
    advanced = Enum.map(advanced, &Map.delete(&1, :placement))

    items = core_nav_items(user, variant) ++ top_level

    if advanced == [] do
      items
    else
      case Enum.find_index(items, &(&1.type == :group && &1.label == "Advanced")) do
        nil -> items ++ [%{type: :group, label: "Advanced", items: advanced}]
        index -> List.update_at(items, index, &%{&1 | items: &1.items ++ advanced})
      end
    end
  end

  defp core_nav_items(user, nil), do: core_nav_items(user)
  defp core_nav_items(_user, _variant), do: []

  defp core_nav_items(%User{role: :admin}) do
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
            %{type: :link, label: "Tags", to: ~p"/tags"},
            %{type: :link, label: "Help", to: ~p"/help"}
          ]
        }
      ]
  end

  defp core_nav_items(%User{role: role})
       when role in [:documentation, :documentation_light] do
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
            %{type: :link, label: "Tags", to: ~p"/tags"},
            %{type: :link, label: "Help", to: ~p"/help"}
          ]
        }
      ]
  end

  defp core_nav_items(%User{role: role})
       when role in [:user, :readonly, :commenter] do
    open_cases() ++
      all_cases() ++
      places_actors() ++
      [
        %{type: :link, label: "Live Map", to: ~p"/live-map"},
        %{type: :link, label: "Help", to: ~p"/help"}
      ]
  end

  defp core_nav_items(%User{role: role})
       when role in [:ops_admin] do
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
            %{type: :link, label: "Tags", to: ~p"/tags"},
            %{type: :link, label: "Help", to: ~p"/help"}
          ]
        }
      ]
  end

  defp core_nav_items(%User{role: role})
       when role in [:ops] do
    open_cases() ++
      places_actors() ++
      [
        %{type: :link, label: "Live Map", to: ~p"/live-map"},
        %{
          type: :group,
          label: "Advanced",
          items: [
            %{type: :link, label: "All Cases", to: ~p"/cases"},
            %{type: :link, label: "Help", to: ~p"/help"}
          ]
        }
      ]
  end

  defp core_nav_items(%User{role: :map_only}) do
    [
      %{type: :link, label: "Live Map", to: ~p"/live-map"},
      %{type: :link, label: "Help", to: ~p"/help"}
    ]
  end

  # API users work through the API only.
  defp core_nav_items(%User{role: :api}), do: []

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

  def mobile_nav_items(user, nil), do: mobile_nav_items(user)

  def mobile_nav_items(user, variant) do
    nav_items(user, variant) ++
      [
        %{
          type: :group,
          label: user.name,
          items: [
            %{type: :link, label: "Profile", to: ~p"/users/profile"},
            %{type: :link, label: "Settings", to: ~p"/users/settings"},
            %{type: :link, label: "Log out", to: ~p"/users/log-out", method: :delete}
          ]
        }
      ]
  end

  def mobile_nav_items(%User{role: :map_only}) do
    nav_items(%User{role: :map_only})
  end

  def mobile_nav_items(%User{} = user) do
    nav_items(user) ++
      [
        %{
          type: :group,
          label: user.name,
          items: [
            %{type: :link, label: "Profile", to: ~p"/users/profile"},
            %{type: :link, label: "Settings", to: ~p"/users/settings"},
            %{type: :link, label: "Log out", to: ~p"/users/log-out", method: :delete}
          ]
        }
      ]
  end

  def mobile_nav_items(nil) do
    []
  end
end
