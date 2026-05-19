defmodule AxedCore do
  @moduledoc """
  axed_core: the substrate shared by all axed components.
  """

  @version "0.1.0"

  @doc "Returns the version of axed."
  @spec version() :: String.t()
  def version, do: @version

  @doc "Returns the build timestamp (UTC) baked in at compile time."
  @spec built_at() :: String.t()
  def built_at, do: unquote(DateTime.utc_now() |> DateTime.to_iso8601())
end
