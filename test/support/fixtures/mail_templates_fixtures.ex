defmodule CaseManager.MailTemplatesFixtures do
  @moduledoc """
  This module defines test helpers for creating
  entities via the `CaseManager.MailTemplates` context.
  """

  @doc """
  Generate a mail_template.
  """
  def mail_template_fixture(attrs \\ %{}) do
    {:ok, mail_template} =
      attrs
      |> Enum.into(%{
        body: "some body",
        name: "some name",
        subject: "some subject",
        active: true,
        priority: 1
      })
      |> CaseManager.MailTemplates.create_mail_template()

    mail_template
  end
end
