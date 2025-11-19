defmodule CaseManager.MailTemplates.MailTemplate do
  use Ecto.Schema
  import Ecto.Changeset

  schema "mail_templates" do
    field :name, :string
    field :body, :string
    field :subject, :string
    field :priority, :integer
    field :active, :boolean

    timestamps(type: :utc_datetime)
  end

  @doc false
  def changeset(mail_template, attrs) do
    mail_template
    |> cast(attrs, [:name, :subject, :body, :active, :priority])
    |> validate_required([:name, :subject, :body])
  end
end
