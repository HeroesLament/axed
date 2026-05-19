# Three-Node Mesh Example

A TCP triangle of three axed instances peered with each other, designed
for testing announce forwarding and link relay across multiple transit
hops.

## Topology

```
axed-1 (port 4965)   listens for axed-2, axed-3, and client traffic
axed-2 (port 4966)   listens; dials axed-1
axed-3 (port 4967)   listens; dials axed-1 and axed-2
```

Dial directions are chosen so each edge of the triangle is established
by exactly one side, avoiding the question of who-dials-whom.

## Running

From the axed repository root, in three separate terminals:

```bash
# Terminal 1
AXED_CONFIG=$PWD/examples/three-node-mesh/axed-1.toml \
  AXED_DATA_DIR=$PWD/data-1 \
  iex --name axed-1@127.0.0.1 -S mix

# Terminal 2 (after axed-1 is up)
AXED_CONFIG=$PWD/examples/three-node-mesh/axed-2.toml \
  AXED_DATA_DIR=$PWD/data-2 \
  iex --name axed-2@127.0.0.1 -S mix

# Terminal 3 (after axed-1 and axed-2 are up)
AXED_CONFIG=$PWD/examples/three-node-mesh/axed-3.toml \
  AXED_DATA_DIR=$PWD/data-3 \
  iex --name axed-3@127.0.0.1 -S mix
```

## Verifying

In any axed shell, confirm that AnnounceForwarder is running and that
the destinations store has propagated entries from peers:

```elixir
Process.whereis(RNS.AnnounceForwarder.Supervisor)   # should be a pid
:ets.info(:destinations, :size)                      # 4 once the 3 hailers
                                                     # have all announced
                                                     # (3 hailer destinations
                                                     #  + 1 local GenDestination)
```

## Pairing with hailers

Three hailer instances, one per axed:

```bash
HAILER_DATA_DIR=$PWD/hailer-a HAILER_NAME=Anon  HAILER_TRANSPORT_PORT=4965 iex -S mix
HAILER_DATA_DIR=$PWD/hailer-b HAILER_NAME=Bob   HAILER_TRANSPORT_PORT=4966 iex -S mix
HAILER_DATA_DIR=$PWD/hailer-c HAILER_NAME=Carol HAILER_TRANSPORT_PORT=4967 iex -S mix
```

Each hailer announces its LXMF destination on boot. After ~30 seconds,
all three transit nodes know all three destinations, and messages can
flow across the mesh: any pair of hailers can exchange messages
through the appropriate two-axed transit path.
