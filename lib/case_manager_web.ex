defmodule CaseManagerWeb do
  @moduledoc """
  The entrypoint for defining your web interface, such
  as controllers, components, channels, and so on.

  This can be used in your application as:

      use CaseManagerWeb, :controller
      use CaseManagerWeb, :html

  The definitions below will be executed for every controller,
  component, etc, so keep them short and clean, focused
  on imports, uses and aliases.

  Do NOT define functions inside the quoted expressions
  below. Instead, define additional modules and import
  those modules here.
  """

  def static_paths,
    do:
      ~w(assets fonts images screenshots plugins favicon.ico favicon.svg robots.txt site.webmanifest service-worker.js apple-touch-icon.png favicon-48x48.png web-app-manifest-192x192.png web-app-manifest-512x512.png)

  def router do
    quote do
      use Phoenix.Router, helpers: false

      # Import common connection and controller functions to use in pipelines
      import Plug.Conn
      import Phoenix.Controller
      import Phoenix.LiveView.Router
    end
  end

  def channel do
    quote do
      use Phoenix.Channel
    end
  end

  def controller do
    quote do
      use Phoenix.Controller,
        formats: [:html, :json]

      import Plug.Conn
      use Gettext, backend: CaseManagerWeb.Gettext

      unquote(verified_routes())
    end
  end

  def live_view do
    quote do
      use Permit.Phoenix.LiveView,
        authorization_module: CaseManager.Auth.Authorization

      import CaseManager.Auth.Authorization
      import CaseManagerWeb.UserAuth
      alias CaseManagerWeb.Layouts

      import CaseManagerWeb.FlopFilterTools

      use Phoenix.LiveView

      unquote(html_helpers())

      @impl true
      def base_query(res_context) do
        super(res_context)
        |> apply_flop_filters(res_context)
      end

      # Allow specific LiveViews to override the default Flop-enabled base query
      defoverridable base_query: 1
    end
  end

  def live_component do
    quote do
      use Phoenix.LiveComponent

      import CaseManager.Auth.Authorization
      import CaseManagerWeb.UserAuth

      unquote(html_helpers())
    end
  end

  def html do
    quote do
      use Phoenix.Component

      # Import convenience functions from controllers
      import Phoenix.Controller,
        only: [get_csrf_token: 0, view_module: 1, view_template: 1]

      # Include general helpers for rendering HTML
      unquote(html_helpers())
    end
  end

  defp html_helpers do
    quote do
      # HTML escaping functionality
      import Phoenix.HTML
      # Core UI components and translation
      import CaseManagerWeb.CoreComponents
      import CaseManagerWeb.ExtendedComponents
      import CaseManagerWeb.CommentComposerComponent
      import CaseManagerWeb.LightboxComponent
      use Gettext, backend: CaseManagerWeb.Gettext

      use PhoenixHtmlSanitizer, :basic_html

      # Shortcut for generating JS commands
      alias Phoenix.LiveView.JS

      # Routes generation with the ~p sigil
      unquote(verified_routes())
    end
  end

  def verified_routes do
    quote do
      use Phoenix.VerifiedRoutes,
        endpoint: CaseManagerWeb.Endpoint,
        router: CaseManagerWeb.Router,
        statics: CaseManagerWeb.static_paths()
    end
  end

  @doc """
  When used, dispatch to the appropriate controller/live_view/etc.
  """
  defmacro __using__(which) when is_atom(which) do
    apply(__MODULE__, which, [])
  end
end
