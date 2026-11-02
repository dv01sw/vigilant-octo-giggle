# Maintenance

## Event text fragments

Administrators can configure reusable phrases in `config/overlay/runtime.exs`. Set
`:event_fragments` to a map whose keys are event type strings and whose values
are lists of phrases:

```elixir
config :case_manager, :event_fragments, %{
  "log_entry" => [
    "Responder did not speak English",
    "Follow-up required"
  ],
  "phone_call" => [
    "No interpreter available"
  ]
}
```

The phrases appear as small
buttons below that event type's body or notes field; clicking one inserts it at
the caret. Configuration is shared by all users. Restart the application after
changing the overlay runtime configuration so it reads the new values.
