defmodule Axed.Interface do
  @moduledoc """
  Behaviour every interface module implements.

  An interface is a piece of physical or virtual transport: a UDP socket,
  a TCP listener, a serial port, an SDR, a USB radio. Each interface type
  has its own module under `Axed.Interface.*`.

  Each interface, when started, supervises its own subtree under the
  forwarding plane's DynamicSupervisor. The supervisor for an interface
  always has at least one child: a state GenServer that registers in
  `Axed.Forwarding.Registry` under the interface name. RX/TX processes
  are additional children as needed.

  The `snapshot/1` callback returns the current operational state of the
  interface for display by the operator API and Patchbay.
  """

  @type snapshot :: %{
          required(:name) => String.t(),
          required(:type) => atom(),
          required(:state) => :up | :down | :starting | :draining,
          optional(any()) => any()
        }

  @doc """
  Start the per-interface supervisor.

  Receives `name:` (the interface's name from axed.toml) and `config:`
  (the rest of its axed.toml entry as a map).
  """
  @callback child_spec(keyword()) :: Supervisor.child_spec()

  @doc """
  Return a snapshot of the interface's current operational state.

  Called by `Axed.Forwarding.Interfaces.list/0` for the operator API.
  Must be fast and never block; if data isn't available, return
  what's known and continue.
  """
  @callback snapshot(pid() | atom()) :: snapshot()

  @doc "Convenience: invoke snapshot on a PID by asking it."
  @spec snapshot(pid()) :: snapshot()
  def snapshot(pid) do
    GenServer.call(pid, :snapshot, 1_000)
  end
end
