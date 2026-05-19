defmodule AxedCoreTest do
  use ExUnit.Case

  test "version is reported" do
    assert is_binary(AxedCore.version())
  end

  test "single-node cluster mode by default" do
    assert AxedCore.Cluster.mode() == :single_node
  end

  test "we are the leader in single-node mode" do
    assert AxedCore.Cluster.leader?() == true
    assert AxedCore.Cluster.leader?(:anything) == true
  end

  test "members list contains exactly this node" do
    members = AxedCore.Members.list()
    assert length(members) == 1
    assert hd(members).name == node()
  end
end
