defmodule AxedCore.Event do
  @moduledoc """
  System event record. Produced by every layer of axed, consumed by the
  audit log, Patchbay, and external watchers via the operator API.
  """

  @enforce_keys [:ts, :severity, :category, :message]
  defstruct [:ts, :severity, :category, :message, meta: %{}]

  @type severity :: :info | :warn | :error | :audit

  @type category ::
          :iface
          | :path
          | :link
          | :announce
          | :config
          | :operator
          | :system

  @type t :: %__MODULE__{
          ts: DateTime.t(),
          severity: severity(),
          category: category(),
          message: String.t(),
          meta: map()
        }
end
