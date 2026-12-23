defmodule CaseManagerWeb.Router do
  use CaseManagerWeb, :router

  import CaseManagerWeb.UserAuth
  require CaseManager.Plugins

  require Logger

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {CaseManagerWeb.Layouts, :root}
    plug :protect_from_forgery
    plug :put_browser_headers

    plug :fetch_current_scope_for_user
  end

  pipeline :reduced_browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :protect_from_forgery
    plug :put_reduced_browser_headers

    plug :fetch_current_scope_for_user
  end

  def put_browser_headers(conn, _opts) do
    put_secure_browser_headers(conn, %{
      "content-security-policy" => CaseManagerWeb.ContentSecurityPolicy.browser()
    })
  end

  def put_reduced_browser_headers(conn, _opts) do
    put_secure_browser_headers(conn, %{
      "content-security-policy" => CaseManagerWeb.ContentSecurityPolicy.reduced_browser()
    })
  end

  def verify_api_is_enabled(conn, _opts) do
    if Application.get_env(:case_manager, :enable_api, false) do
      conn
    else
      conn
      |> send_resp(:not_found, "Not found")
      |> halt()
    end
  end

  pipeline :api do
    plug :accepts, ["json"]
    plug :verify_api_is_enabled
    plug :fetch_api_user
  end

  pipeline :api_login do
    plug :accepts, ["json"]
    plug :verify_api_is_enabled
  end

  ## Routes that require admin users
  scope "/", CaseManagerWeb do
    pipe_through [:browser, :require_admin_user]

    live_session :require_admin_user,
      on_mount: [
        {CaseManagerWeb.UserAuth, :ensure_admin},
        Permit.Phoenix.LiveView.AuthorizeHook
      ] do
      live "/users", UserLive.Index, :index
      live "/users/new", UserLive.Index, :new
      live "/users/:id/edit", UserLive.Index, :edit

      scope "/", alias: false do
        CaseManager.Plugins.install_live_routes(:admin)
      end
    end
  end

  scope "/", alias: false do
    pipe_through [:browser, :require_docs_user]

    live_session :require_docs_user,
      on_mount: [
        {CaseManagerWeb.UserAuth, :ensure_docs},
        Permit.Phoenix.LiveView.AuthorizeHook
      ] do
      live "/actors/similarity-merge", CaseManagerWeb.ActorLive.SimilarityMerge, :similarity_merge

      CaseManager.Plugins.install_live_routes(:docs)
    end
  end

  scope "/" do
    pipe_through [:reduced_browser, :require_regular_user]
    CaseManager.Plugins.install_controller_routes(:regular_reduced)
  end

  ## Routes that require logged-in
  scope "/", CaseManagerWeb do
    pipe_through [:browser, :require_regular_user]

    get "/attachments/:id/file", AttachmentController, :file

    live_session :require_regular_user,
      on_mount: [
        {CaseManagerWeb.UserAuth, :require_authenticated},
        Permit.Phoenix.LiveView.AuthorizeHook
      ] do
      live "/cases", CaseLive.Index, :index
      live "/cases/new", CaseLive.Index, :new
      live "/cases/:id/edit", CaseLive.Index, :edit
      live "/cases/:id", CaseLive.Show, :show
      live "/cases/:id/show/edit", CaseLive.Edit, :edit

      live "/events", EventLive.Index, :index
      live "/events/new", EventLive.Index, :new
      live "/events/:id/edit", EventLive.Index, :edit
      live "/events/:id", EventLive.Show, :show
      live "/events/:id/show/edit", EventLive.Show, :edit

      live "/positions", PositionLive.Index, :index
      live "/positions/new", PositionLive.Index, :new
      live "/positions/:id/edit", PositionLive.Index, :edit
      live "/positions/:id", PositionLive.Show, :show
      live "/positions/:id/show/edit", PositionLive.Show, :edit

      live "/passengers", PassengerLive.Index, :index
      live "/passengers/new", PassengerLive.Index, :new
      live "/passengers/:id/edit", PassengerLive.Index, :edit

      live "/passengers/:id", PassengerLive.Show, :show
      live "/passengers/:id/show/edit", PassengerLive.Show, :edit

      live "/attachment", AttachmentLive.Index, :index
      live "/attachment/new", AttachmentLive.Form, :new
      live "/attachment/:id", AttachmentLive.Show, :show
      live "/attachment/:id/edit", AttachmentLive.Form, :edit

      live "/actors", ActorLive.Index, :index
      live "/actors/new", ActorLive.Index, :new
      live "/actors/:id/edit", ActorLive.Index, :edit

      live "/actors/:id", ActorLive.Show, :show
      live "/actors/:id/show/edit", ActorLive.Show, :edit
      live "/actors/:id/show/merge", ActorLive.Show, :merge

      scope "/", alias: false do
        CaseManager.Plugins.install_live_routes(:regular)
      end

      live "/places", PlaceLive.Index, :index
      live "/places/new", PlaceLive.Index, :new
      live "/places/:id/edit", PlaceLive.Index, :edit

      live "/places/:id", PlaceLive.Show, :show
      live "/places/:id/show/edit", PlaceLive.Show, :edit

      live "/mail_templates", MailTemplateLive.Index, :index
      live "/mail_templates/new", MailTemplateLive.Index, :new
      live "/mail_templates/:id/edit", MailTemplateLive.Index, :edit

      live "/mail_templates/:id", MailTemplateLive.Show, :show
      live "/mail_templates/:id/show/edit", MailTemplateLive.Show, :edit

      live "/zones", ZoneLive.Index, :index
      live "/zones/new", ZoneLive.Index, :new
      live "/zones/:id/edit", ZoneLive.Index, :edit

      live "/zones/:id", ZoneLive.Show, :show
      live "/zones/:id/show/edit", ZoneLive.Show, :edit

      live "/users/profile", UserLive.Profile, :edit
      live "/users/settings", UserLive.Settings, :edit
      live "/users/settings/confirm-email/:token", UserLive.Settings, :confirm_email

      live "/tags", TagLive.Index, :index
      live "/tags/new", TagLive.Index, :new
      live "/tags/:id/edit", TagLive.Index, :edit

      live "/tags/:id", TagLive.Show, :show
      live "/tags/:id/show/edit", TagLive.Show, :edit
      live "/tags/:id/show/merge", TagLive.Show, :merge

      live "/dashboard", CaseLive.Dashboard, :index
      live "/dashboard/new", CaseLive.Dashboard, :new
      live "/dashboard/:id/edit", CaseLive.Dashboard, :edit
    end

    post "/users/update-password", UserSessionController, :update_password
  end

  ## Routes that require any authenticated user
  scope "/", CaseManagerWeb do
    pipe_through [:browser, :require_authenticated_user]

    get "/", HomeController, :index

    live_session :require_authenticated_user,
      on_mount: [{CaseManagerWeb.UserAuth, :require_authenticated}] do
      live "/help", HelpLive, :show
      live "/help/:page", HelpLive, :show

      live "/live-map", LiveMap.Show, :show
      live "/live-map/settings", LiveMap.Show, :settings
      live "/live-map/marker", LiveMap.Show, :marker
      live "/live-map/playback", LiveMap.Show, :playback

      scope "/", alias: false do
        CaseManager.Plugins.install_live_routes(:authenticated)
      end
    end
  end

  ## Routes that require logged-out
  scope "/", CaseManagerWeb do
    pipe_through [:browser]

    live_session :current_user,
      on_mount: [{CaseManagerWeb.UserAuth, :mount_current_scope}] do
      live "/users/log-in", UserLive.Login, :new
      live "/users/reset-password", UserLive.ForgotPassword, :new
    end

    post "/users/log-in", UserSessionController, :create
    delete "/users/log-out", UserSessionController, :delete
  end

  # API login endpoint is unauthenticated
  scope "/api/log_in", CaseManagerWeb do
    pipe_through :api_login

    post "/", ApiLoginController, :create
  end

  scope "/api/log_out", CaseManagerWeb do
    pipe_through :api_login

    post "/", ApiLoginController, :delete
  end

  # API endpoints are authenticated
  scope "/api", CaseManagerWeb do
    pipe_through :api

    get "/cases/name/:name", CaseController, :find_by_name

    resources "/cases", CaseController, except: [:new, :edit] do
      resources "/positions", PositionController, only: [:index, :create, :show]
      resources "/events", EventController, only: [:index, :create, :show]
    end

    resources "/events", EventController, only: [:show]
    resources "/positions", PositionController, only: [:show]

    post "/delete-all", CaseController, :delete_all
  end

  # Enable LiveDashboard and Swoosh mailbox preview in development
  if Application.compile_env(:case_manager, :dev_routes) do
    # If you want to use the LiveDashboard in production, you should put
    # it behind authentication and allow only admins to access it.
    # If your application does not have an admins-only section yet,
    # you can use Plug.BasicAuth to set up some basic authentication
    # as long as you are also using SSL (which you should anyway).
    import Phoenix.LiveDashboard.Router

    scope "/dev" do
      pipe_through :browser

      live_dashboard "/dashboard", metrics: CaseManagerWeb.Telemetry
      forward "/mailbox", Plug.Swoosh.MailboxPreview
    end
  end
end
