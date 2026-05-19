# axed

A userspace Reticulum Transport Node and switch, written in Elixir.

axed is designed in the lineage of Erlang telecom switches — the kind
that ran AXE and AXD-301 boxes — but updated for modern Reticulum mesh
networking. It routes Reticulum packets between configured interfaces,
maintains a learned path table, and exposes an operator API used by the
`axectl` utility and the Patchbay TUI.

## Architecture

Four OTP applications in an umbrella:

  * **axed_core** — substrate: config, event bus, audit log, cluster-shape
    stubs. No networking.
  * **axed_node** — the switch itself. Two subtrees: `Axed.Control` (path
    table, peer registry) and `Axed.Forwarding` (per-interface supervisors).
    This separation is intentional — control plane and forwarding plane
    have different latency and reliability budgets.
  * **axed_ops** — operator API. The RPC surface that `axectl` and Patchbay
    call into. Includes the live-upgrade worker.
  * **axed_tui** — Patchbay, the operator console. Ratatouille-based,
    modeled on AXE/Junos operator interfaces.

## Status

**0.1.0 — scaffolding.** Releases-shaped from commit one. Single-node;
virtual chassis is a future feature with the API seams already in place.
No Reticulum networking wired in yet — interfaces start, register, and
expose snapshots, but no packets move.

## Developing

On macOS or Linux:

    make deps
    make compile
    make test
    make run        # launches iex with axed

To see Patchbay against a dev node:

    make run        # in one terminal
    make patchbay   # in another, hits the dev release

## Packaging (Linux only)

    make deb

Produces a `.deb` that installs to `/opt/axed/`, creates the `axed` user,
installs the systemd unit, and starts the service. On upgrade, the
postinst attempts a hot relup via `axectl upgrade`; on any failure it
falls back to `systemctl restart`.

## Operator commands

    axectl status
    axectl interfaces
    axectl path-table
    axectl events
    axectl tui              # launches Patchbay
    axectl upgrade 0.2.0    # hot upgrade to a staged release

## License

WTFPL.
