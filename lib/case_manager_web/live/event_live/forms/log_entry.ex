defmodule CaseManagerWeb.EventLive.Forms.LogEntry do
  use CaseManagerWeb, :html

  import CaseManagerWeb.CommentComposerComponent
  import CaseManagerWeb.EventFragmentsComponent

  attr :form, :any, required: true
  attr :uploads, :any, required: true
  attr :target, :any, required: true
  attr :fragments, :list, default: []

  def create_fields(assigns) do
    ~H"""
    <.comment_composer
      form={@form}
      uploads={@uploads}
      target={@target}
      textarea_id="event_form_small_textarea"
      placeholder={gettext("Add a new comment")}
    />
    <.event_fragments fragments={@fragments} target="event_form_small_textarea" />
    """
  end

  attr :form, :any, required: true
  attr :fragments, :list, default: []

  def edit_fields(assigns) do
    ~H"""
    <.input field={@form[:title]} type="text" label="Title" />
    <.input field={@form[:body]} type="textarea" label="Body" />
    <.event_fragments fragments={@fragments} target={@form[:body].id} />
    <.input
      field={@form[:cases]}
      type="select"
      label="Associated cases"
      multiple
      autocomplete="on"
      options={Enum.map(CaseManager.Cases.list_open_cases(), &{&1.name, &1.id})}
      value={if is_list(@form.data.cases), do: Enum.map(@form.data.cases, & &1.id), else: []}
    />
    """
  end
end
