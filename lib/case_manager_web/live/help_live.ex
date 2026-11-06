defmodule CaseManagerWeb.HelpLive do
  use CaseManagerWeb, :live_view

  @guide_dir Path.expand("../../../guides", __DIR__)
  @guides [
    {"overview", "Overview", "OVERVIEW.md"},
    {"livemap", "LiveMap", "LIVEMAP.md"},
    {"rest-api", "REST API", "REST_API.md"},
    {"schemas", "Schemas", "SCHEMAS.md"}
  ]

  for {_slug, _title, filename} <- @guides do
    @external_resource Path.join(@guide_dir, filename)
  end

  @pages Enum.map(@guides, fn {slug, title, filename} ->
           %{slug: slug, title: title, body: File.read!(Path.join(@guide_dir, filename))}
         end)

  @impl true
  def mount(_params, _session, socket) do
    {:ok, assign(socket, :pages, @pages)}
  end

  @impl true
  def handle_params(params, _uri, socket) do
    slug = Map.get(params, "page", "overview")

    case Enum.find(@pages, &(&1.slug == slug)) do
      nil ->
        {:noreply, push_navigate(socket, to: ~p"/help")}

      page ->
        {:noreply,
         socket
         |> assign(:page, page)
         |> assign(:body, rewrite_guide_links(page.body))
         |> assign(:page_title, "#{page.title} Help")}
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_scope={@current_scope}>
      <div id="help-page" class="grid gap-6 lg:grid-cols-[13rem_minmax(0,1fr)]">
        <aside
          id="help-sidebar"
          class="lg:sticky lg:top-24 lg:self-start border border-base-300 bg-base-200/60 rounded-lg p-2"
        >
          <nav aria-label="Help pages">
            <ul class="menu menu-sm">
              <li :for={page <- @pages}>
                <.link
                  navigate={help_path(page.slug)}
                  class={[
                    "rounded-md",
                    page.slug == @page.slug && "active font-semibold"
                  ]}
                >
                  {page.title}
                </.link>
              </li>
            </ul>
          </nav>
        </aside>

        <article id="help-content" class="min-w-0">
          <header class="mb-6">
            <p class="text-sm font-semibold uppercase text-base-content/60">Help</p>
            <h1 class="text-3xl font-semibold leading-tight">{@page.title}</h1>
          </header>

          <.markdown text={@body} class="max-w-none" />
        </article>
      </div>
    </Layouts.app>
    """
  end

  defp help_path("overview"), do: ~p"/help"
  defp help_path(slug), do: ~p"/help/#{slug}"

  defp rewrite_guide_links(body) do
    body
    |> String.replace("../priv/static/screenshots/", "/screenshots/")
    |> String.replace("](OVERVIEW.md)", "](#{help_path("overview")})")
    |> String.replace("](LIVEMAP.md)", "](#{help_path("livemap")})")
    |> String.replace("](REST_API.md)", "](#{help_path("rest-api")})")
    |> String.replace("](SCHEMAS.md)", "](#{help_path("schemas")})")
  end
end
