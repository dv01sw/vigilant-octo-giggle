defmodule CaseManagerWeb.ContentSecurityPolicy do
  @moduledoc false

  alias CaseManager.Uploads

  def browser do
    directives(
      default_src: ["'self'"],
      connect_src:
        [
          "'self'",
          "data:",
          "wss:",
          "*.mapbox.com",
          "*.appsignal.com",
          "https://appsignal-endpoint.net"
        ] ++ Uploads.csp_origins(),
      script_src: ["'self'", "'unsafe-eval'", "blob:"],
      script_src_elem: ["'self'", "blob:"],
      script_src_attr: ["'none'"],
      style_src: ["'self'", "'unsafe-inline'"],
      img_src:
        [
          "'self'",
          "data:",
          "blob:",
          "*.mapbox.com",
          "*.appsignal.com",
          "https://appsignal-endpoint.net"
        ] ++ Uploads.csp_origins(),
      font_src: ["'self'", "data:"],
      worker_src: ["'self'", "blob:"],
      form_action: ["'self'"]
    )
  end

  def reduced_browser do
    directives(
      default_src: ["'self'"],
      connect_src:
        ["'self'", "wss:", "*.appsignal.com", "https://appsignal-endpoint.net"] ++
          Uploads.csp_origins(),
      script_src: ["'self'", "'unsafe-eval'", "blob:"],
      script_src_elem: ["'self'", "blob:"],
      script_src_attr: ["'none'"],
      style_src: ["'self'", "'unsafe-inline'"],
      img_src:
        ["'self'", "data:", "blob:", "*.appsignal.com", "https://appsignal-endpoint.net"] ++
          Uploads.csp_origins(),
      font_src: ["'self'", "data:"],
      form_action: ["'self'"]
    )
  end

  defp directives(keyword) do
    keyword
    |> Enum.map_join("; ", fn {directive, values} ->
      "#{directive_name(directive)} #{Enum.uniq(values) |> Enum.join(" ")}"
    end)
    |> Kernel.<>(";")
  end

  defp directive_name(directive) do
    directive
    |> Atom.to_string()
    |> String.replace("_", "-")
  end
end
