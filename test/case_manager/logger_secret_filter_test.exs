defmodule CaseManager.LoggerSecretFilterTest do
  use ExUnit.Case, async: false

  import ExUnit.CaptureLog

  alias CaseManager.LoggerSecretFilter
  alias CaseManagerWeb.FallbackController

  require Logger

  test "redacts secrets from an OTP GenServer termination report" do
    secret = "mailbox-password-that-must-not-be-logged"

    event = %{
      level: :error,
      msg:
        {:report,
         %{
           label: {:gen_server, :terminate},
           report: %{
             last_message: {:continue, [name: :ops_inbox, password: secret]},
             state: %{password: secret}
           }
         }},
      meta: %{}
    }

    assert redacted_event = LoggerSecretFilter.filter(event, [])
    refute inspect(redacted_event) =~ secret
    assert inspect(redacted_event) =~ "[REDACTED]"
  end

  test "redacts a password from a real GenServer last-message log" do
    secret = "real-crash-report-secret"

    log =
      capture_log(fn ->
        {:ok, pid} = CaseManager.LoggerCrashingGenServer.start()
        monitor = Process.monitor(pid)

        send(pid, {:crash, password: secret})

        assert_receive {:DOWN, ^monitor, :process, ^pid, _reason}
      end)

    assert log =~ "Last message"
    assert log =~ "[REDACTED]"
    refute log =~ secret
  end

  test "redacts atom and string sensitive keys in nested data" do
    value = %{
      _csrf_token: "form-csrf-secret",
      password: "first-secret",
      nested: [
        {"token", "second-secret"},
        %{authorization: "third-secret"},
        {"_csrf_token", "session-csrf-secret"},
        {"x-csrf-token", "header-csrf-secret"}
      ],
      safe: "visible"
    }

    assert LoggerSecretFilter.redact(value) == %{
             _csrf_token: "[REDACTED]",
             password: "[REDACTED]",
             nested: [
               {"token", "[REDACTED]"},
               %{authorization: "[REDACTED]"},
               {"_csrf_token", "[REDACTED]"},
               {"x-csrf-token", "[REDACTED]"}
             ],
             safe: "visible"
           }
  end

  test "redacts the raw long-poll body from a real GenServer crash report" do
    body = "_csrf_token=long-poll-csrf-secret"

    log =
      capture_log(fn ->
        {:ok, pid} = CaseManager.LoggerCrashingGenServer.start()
        monitor = Process.monitor(pid)

        send(pid, {:dispatch, self(), {body, :text}, make_ref()})

        assert_receive {:DOWN, ^monitor, :process, ^pid, {%Jason.DecodeError{} = error, _stack}}
        assert LoggerSecretFilter.redact(error).data == "[REDACTED]"
      end)

    assert log =~ "Jason.DecodeError"
    assert log =~ "Last message: {:dispatch"
    assert log =~ ~s({"[REDACTED]", :text})
    refute log =~ "long-poll-csrf-secret"
  end

  test "redacts connection data from a formatted Bandit exception and its metadata" do
    cookie = "synthetic-session-cookie"
    conn = Plug.Conn.put_req_header(Plug.Test.conn(:get, "/attachment"), "cookie", cookie)
    args = [conn, :timeout]
    location = [file: ~c"fallback_controller.ex", line: 11]
    stacktrace = [{FallbackController, :call, args, location}]

    error = %FunctionClauseError{
      module: FallbackController,
      function: :call,
      arity: 2,
      args: args
    }

    message = Exception.format(:error, %{error | args: nil}, stacktrace)
    assert message =~ cookie

    metadata = Bandit.Logger.logger_metadata_for(:error, error, stacktrace, conn: conn)
    event = %{level: :error, msg: {:string, message}, meta: Map.new(metadata)}

    assert %{meta: %{crash_reason: {safe_error, safe_stacktrace}} = safe_meta} =
             LoggerSecretFilter.filter(event, [])

    assert safe_error.args == nil
    assert safe_stacktrace == [{FallbackController, :call, 2, location}]
    refute Map.has_key?(safe_meta, :conn)
    refute inspect(safe_meta) =~ cookie

    log = capture_log(fn -> Logger.error(message, metadata) end)
    assert log =~ "FunctionClauseError"
    assert log =~ "fallback_controller.ex:11: CaseManagerWeb.FallbackController.call/2"
    refute log =~ cookie
    refute log =~ "%Plug.Conn{"
  end

  test "ignores events without secrets" do
    event = %{level: :info, msg: {:string, "safe message"}, meta: %{}}

    assert LoggerSecretFilter.filter(event, []) == :ignore
  end
end
