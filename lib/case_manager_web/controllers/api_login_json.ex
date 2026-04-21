defmodule CaseManagerWeb.ApiLoginJSON do
  def login(%{api_token: api_token}) do
    %{data: %{api_token: api_token}}
  end

  def login(%{error: error}) do
    %{error: error}
  end

  def login(_) do
    %{error: "Invalid credentials"}
  end

  def logout(%{result: {:ok, _}}) do
    %{data: %{message: "Logged out"}}
  end

  def logout(_) do
    %{error: "Failed to log out"}
  end
end
