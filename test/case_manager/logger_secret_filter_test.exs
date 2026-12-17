defmodule CaseManager.LoggerSecretFilterTest do
  use ExUnit.Case, async: false

  import ExUnit.CaptureLog

  alias CaseManager.LoggerSecretFilter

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
      password: "first-secret",
      nested: [{"token", "second-secret"}, %{authorization: "third-secret"}],
      safe: "visible"
    }

    assert LoggerSecretFilter.redact(value) == %{
             password: "[REDACTED]",
             nested: [
               {"token", "[REDACTED]"},
               %{authorization: "[REDACTED]"}
             ],
             safe: "visible"
           }
  end

  test "ignores events without secrets" do
    event = %{level: :info, msg: {:string, "safe message"}, meta: %{}}

    assert LoggerSecretFilter.filter(event, []) == :ignore
  end
end
