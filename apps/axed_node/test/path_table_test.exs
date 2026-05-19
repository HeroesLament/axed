defmodule Axed.Path.TableTest do
  use ExUnit.Case, async: false

  alias Axed.Path
  alias Axed.Path.Table

  @dest <<0x6a, 0x3b, 0xf2, 0xa8>> <> :crypto.strong_rand_bytes(12)

  setup do
    # Clean any leftover entry for the test destination.
    Table.delete(@dest)
    :ok
  end

  test "update then lookup roundtrips" do
    path = %Path{
      destination: @dest,
      interface: "eth-udp-test",
      hops: 2,
      learned_at: DateTime.utc_now()
    }

    :ok = Table.update(@dest, path)
    assert %Path{interface: "eth-udp-test", hops: 2} = Table.lookup(@dest)
  end

  test "lookup of unknown destination returns nil" do
    assert Table.lookup(:crypto.strong_rand_bytes(16)) == nil
  end

  test "delete removes the entry" do
    path = %Path{destination: @dest, interface: "eth-udp-test"}
    :ok = Table.update(@dest, path)
    :ok = Table.delete(@dest)
    assert Table.lookup(@dest) == nil
  end
end
