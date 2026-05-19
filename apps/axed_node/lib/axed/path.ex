defmodule Axed.Path do
  @moduledoc """
  A learned path to a destination.
  """

  @enforce_keys [:destination, :interface]
  defstruct [
    :destination,
    :next_hop,
    :interface,
    :expires_at,
    :learned_at,
    hops: 1
  ]

  @type t :: %__MODULE__{
          destination: binary(),
          next_hop: binary() | nil,
          interface: String.t(),
          hops: non_neg_integer(),
          expires_at: DateTime.t() | nil,
          learned_at: DateTime.t() | nil
        }
end
