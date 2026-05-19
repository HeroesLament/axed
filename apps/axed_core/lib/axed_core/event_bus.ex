defmodule AxedCore.EventBus do
  @moduledoc """
  In-process pub/sub for system events.

  Subscribers receive `{:axed_event, event}` messages. Events feed Patchbay's
  Events pane, the audit log, and any external watchers attached via
  `axectl events --follow`.

  This is deliberately simple. Registry-based, no persistence, no replay.
  Persistence is the AuditLog's job; replay is a future concern.

  ## Event shape

      %AxedCore.Event{
        ts: ~U[2026-05-18 14:22:01.123Z],
        severity: :info,           # :info | :warn | :error | :audit
        category: :iface,          # :iface | :path | :link | :announce | :config | :operator
        message: "eth-udp-1 state up",
        meta: %{iface: "eth-udp-1"}
      }
  """

  require Logger

  @registry __MODULE__.Registry

  # ==========================================================================
  # Public API
  # ==========================================================================

  def child_spec(_arg) do
    %{
      id: __MODULE__,
      start: {__MODULE__, :start_link, []},
      type: :supervisor
    }
  end

  def start_link do
    Registry.start_link(keys: :duplicate, name: @registry)
  end

  @doc """
  Subscribe the calling process to events. Optionally filter by category.

      AxedCore.EventBus.subscribe()           # all events
      AxedCore.EventBus.subscribe(:iface)     # only interface events
  """
  @spec subscribe(atom() | :all) :: {:ok, pid()} | {:error, term()}
  def subscribe(category \\ :all) do
    Registry.register(@registry, category, [])
  end

  @doc "Unsubscribe the calling process from a category."
  @spec unsubscribe(atom() | :all) :: :ok
  def unsubscribe(category \\ :all) do
    Registry.unregister(@registry, category)
  end

  @doc """
  Publish an event. Subscribers to the specific category AND to `:all`
  both receive it.
  """
  @spec publish(AxedCore.Event.t()) :: :ok
  def publish(%AxedCore.Event{} = event) do
    dispatch = fn entries ->
      for {pid, _} <- entries, do: send(pid, {:axed_event, event})
    end

    Registry.dispatch(@registry, event.category, dispatch)
    Registry.dispatch(@registry, :all, dispatch)

    # Also log it. AuditLog will pick this up via its own subscription.
    log(event)
    :ok
  end

  @doc """
  Convenience for emitting an event without constructing the struct.

      AxedCore.EventBus.emit(:info, :iface, "eth-udp-1 state up",
        iface: "eth-udp-1")
  """
  @spec emit(atom(), atom(), String.t(), keyword()) :: :ok
  def emit(severity, category, message, meta \\ []) do
    publish(%AxedCore.Event{
      ts: DateTime.utc_now(),
      severity: severity,
      category: category,
      message: message,
      meta: Map.new(meta)
    })
  end

  # ==========================================================================
  # Internals
  # ==========================================================================

  defp log(%{severity: sev, category: cat, message: msg}) do
    level =
      case sev do
        :info -> :info
        :warn -> :warning
        :error -> :error
        :audit -> :info
      end

    Logger.log(level, "[#{cat}] #{msg}")
  end
end
