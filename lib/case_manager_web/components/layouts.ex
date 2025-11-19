defmodule CaseManagerWeb.Layouts do
  import CaseManagerWeb.Components.NavigationComponent
  use CaseManagerWeb, :html

  embed_templates "layouts/*"
end
