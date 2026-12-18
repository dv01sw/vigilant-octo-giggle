defmodule CaseManager.LoggerSecretFilter do
  @moduledoc false

  @redacted "[REDACTED]"
  @sensitive_keys [
    :_csrf_token,
    :api_token,
    :authorization,
    :password,
    :secret,
    :secret_key_base,
    :token,
    :"x-csrf-token",
    "_csrf_token",
    "api_token",
    "authorization",
    "password",
    "secret",
    "secret_key_base",
    "token",
    "x-csrf-token"
  ]

  def install do
    case :logger.add_primary_filter(
           :case_manager_redact_secrets,
           {&__MODULE__.filter/2, []}
         ) do
      :ok -> :ok
      {:error, {:already_exist, :case_manager_redact_secrets}} -> :ok
    end
  end

  def filter(%{msg: {:report, report}} = event, _options) do
    try do
      redacted_event = put_in(event, [:msg], {:report, redact(report)})

      if redacted_event == event, do: :ignore, else: redacted_event
    rescue
      _error -> :stop
    catch
      _kind, _reason -> :stop
    end
  end

  def filter(_event, _options), do: :ignore

  def redact({key, _value}) when key in @sensitive_keys, do: {key, @redacted}

  # Phoenix long-poll termination reports include the raw client message.
  def redact({:dispatch, client_ref, {body, opcode}, ref})
      when is_binary(body) and opcode in [:text, :binary] do
    {:dispatch, client_ref, {@redacted, opcode}, ref}
  end

  def redact(tuple) when is_tuple(tuple) do
    tuple
    |> Tuple.to_list()
    |> Enum.map(&redact/1)
    |> List.to_tuple()
  end

  def redact(%Jason.DecodeError{} = error) do
    %{error | data: @redacted, token: @redacted}
  end

  def redact(%module{} = struct) do
    redacted_fields = struct |> Map.from_struct() |> redact()
    struct(module, redacted_fields)
  end

  def redact(map) when is_map(map) do
    Enum.reduce(map, map, fn
      {key, _value}, redacted_map when key in @sensitive_keys ->
        Map.put(redacted_map, key, @redacted)

      {key, value}, redacted_map ->
        Map.put(redacted_map, key, redact(value))
    end)
  end

  def redact([]), do: []
  def redact([head | tail]), do: [redact(head) | redact(tail)]
  def redact(value), do: value
end
