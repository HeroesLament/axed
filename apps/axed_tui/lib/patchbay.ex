defmodule Patchbay do
  @moduledoc """
  Patchbay — the axed TUI.

  Polling render loop using `owl`. Reads state from `Axed.Operator` and
  redraws on a tick. Press Ctrl-C to exit.

  ## Running

      bin/axed eval 'Patchbay.run()'

  Or in dev:

      iex -S mix
      iex> Patchbay.run()

  ## Status

  This is the read-only operator console. Interactive keystroke handling
  (vim-style filter, i/p/l/e navigation, drain/restart commands) lands
  once the underlying data is real enough to warrant navigating. For
  0.1.0, watching state evolve is the whole point.
  """

  @tick_ms 1_000

  def run do
    IO.write(IO.ANSI.clear() <> IO.ANSI.home())

    parent = self()
    reader = spawn_link(fn -> input_loop(parent) end)

    loop(reader)
  after
    IO.write(IO.ANSI.reset() <> "\e[?25h")
  end

  # Input listener: reads one character at a time from stdin and sends
  # control messages back to the render loop. Runs in a separate process
  # so it doesn't block the tick.
  defp input_loop(parent) do
    case IO.getn("", 1) do
      :eof ->
        :ok

      {:error, _} ->
        :ok

      "q" ->
        send(parent, :patchbay_quit)

      "Q" ->
        send(parent, :patchbay_quit)

      _other ->
        input_loop(parent)
    end
  end

  defp loop(reader) do
    render()

    receive do
      :patchbay_quit ->
        Process.exit(reader, :kill)
        :ok
    after
      @tick_ms ->
        loop(reader)
    end
  end

  defp render do
    IO.write(IO.ANSI.home() <> IO.ANSI.clear())

    status = safe(&Axed.Operator.status/0, nil)
    interfaces = safe(&Axed.Operator.interfaces/0, [])
    paths = safe(&Axed.Operator.path_table/0, [])
    events = safe(&Axed.Operator.audit/0, [])

    Owl.IO.puts(header(status))
    Owl.IO.puts("")

    Owl.IO.puts(
      Owl.Box.new(interfaces_block(interfaces),
        title: " Interfaces ",
        min_width: 80
      )
    )

    Owl.IO.puts(
      Owl.Box.new(paths_block(paths),
        title: " Path Table [#{length(paths)}] ",
        min_width: 80
      )
    )

    Owl.IO.puts(
      Owl.Box.new(events_block(events),
        title: " Events ",
        min_width: 80
      )
    )

    Owl.IO.puts("")
    Owl.IO.puts(footer())
  end

  # ==========================================================================
  # Sections
  # ==========================================================================

  defp header(nil), do: Owl.Data.tag(" axed — (daemon not reachable)", :red)

  defp header(%{version: v, node: n, uptime_seconds: s}) do
    [
      Owl.Data.tag(" axed ", :cyan),
      v,
      Owl.Data.tag(" — ", :light_black),
      to_string(n),
      Owl.Data.tag(" — up ", :light_black),
      uptime(s)
    ]
  end

  defp interfaces_block([]), do: Owl.Data.tag("  no interfaces configured", :light_black)

  defp interfaces_block(ifaces) do
    rows =
      for iface <- ifaces do
        [
          "  ",
          String.pad_trailing(short_name(iface[:name]), 28),
          " ",
          String.pad_trailing(to_string(iface[:type] || ""), 12),
          " ",
          state_tag(iface[:state]),
          "  ",
          to_string(iface[:bind] || "")
        ]
      end

    Owl.Data.unlines(rows)
  end

  # Truncate long interface names (e.g. GenDestination hashes) for the
  # at-a-glance pane. Full names available via axectl interface <name>.
  defp short_name(nil), do: "?"

  defp short_name(name) when is_binary(name) do
    cond do
      String.length(name) <= 26 -> name
      true -> String.slice(name, 0, 25) <> "…"
    end
  end

  defp short_name(other), do: to_string(other)

  defp paths_block([]), do: Owl.Data.tag("  no paths learned", :light_black)

  defp paths_block(paths) do
    rows =
      for p <- Enum.take(paths, 10) do
        [
          "  ",
          String.pad_trailing(short_hash(p.destination), 14),
          String.pad_trailing(p.interface, 16),
          to_string(p.hops),
          " hops"
        ]
      end

    Owl.Data.unlines(rows)
  end

  defp events_block([]), do: Owl.Data.tag("  no recent events", :light_black)

  defp events_block(events) do
    rows =
      for e <- Enum.take(events, 10) do
        [
          "  ",
          format_time(e.ts),
          "  ",
          severity_tag(e.severity),
          "  ",
          e.message
        ]
      end

    Owl.Data.unlines(rows)
  end

  defp footer do
    Owl.Data.tag(" [q]uit — more interactive keys coming soon ", :light_black)
  end

  # ==========================================================================
  # Helpers
  # ==========================================================================

  defp safe(fun, default) do
    fun.()
  rescue
    _ -> default
  catch
    _, _ -> default
  end

  defp uptime(s) do
    d = div(s, 86_400)
    h = div(rem(s, 86_400), 3_600)
    m = div(rem(s, 3_600), 60)
    "#{d}d #{h}h #{m}m"
  end

  defp state_tag(:up), do: Owl.Data.tag("up      ", :green)
  defp state_tag(:down), do: Owl.Data.tag("down    ", :red)
  defp state_tag(:starting), do: Owl.Data.tag("starting", :yellow)
  defp state_tag(:draining), do: Owl.Data.tag("draining", :yellow)
  defp state_tag(other), do: to_string(other)

  defp severity_tag(:audit), do: Owl.Data.tag("AUDIT", :cyan)
  defp severity_tag(:info), do: Owl.Data.tag("INFO ", :light_black)
  defp severity_tag(:warn), do: Owl.Data.tag("WARN ", :yellow)
  defp severity_tag(:error), do: Owl.Data.tag("ERROR", :red)
  defp severity_tag(s), do: to_string(s)

  defp format_time(dt) do
    dt |> DateTime.to_time() |> Time.truncate(:second) |> Time.to_string()
  end

  defp short_hash(<<a, b, c, d, e, f, _::binary>>) do
    Base.encode16(<<a, b, c, d, e, f>>, case: :lower) <> "…"
  end

  defp short_hash(_), do: "?"
end
