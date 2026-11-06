defmodule CaseManagerWeb.ErrorHTML do
  use CaseManagerWeb, :html

  embed_templates "error_html/*"

  def error_msg("404.html"), do: "Sorry, the page you are looking for does not exist."

  def error_msg("500.html"),
    do:
      "The application could not process your request. Please let the administrators know (including details: what did you want to do, at what time etc)"

  def error_msg(template) do
    Phoenix.Controller.status_message_from_template(template)
  end

  def render(template, assigns) do
    assigns = Map.put(assigns, :message, error_msg(template))

    case CaseManager.Plugins.error_renderer() do
      nil -> error_page(assigns)
      renderer -> renderer.render(template, assigns)
    end
  end
end
