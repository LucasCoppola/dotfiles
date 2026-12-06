import { View, div } from "gpui-kit";
import { checking, focused, hc, nextCommand, run } from "herdr";

const directionKeys = new Map([
  ["left", "ctrl-h"],
  ["down", "ctrl-j"],
  ["up", "ctrl-k"],
  ["right", "ctrl-l"],
]);

function runningNeovim(terminal) {
  const foreground = terminal?.foreground;
  return [foreground?.name, foreground?.argv?.[0]].some(
    (name) => typeof name === "string" && /(?:^|[/\\])(?:nvim|nvimdiff)(?:\.exe)?$/i.test(name),
  );
}

async function navigateVimPane(command) {
  const focus = focused();
  if (!focus?.pane || !focus.terminal) return;

  // The editor calls this only after wincmd reaches an edge. Reject stale or
  // unrelated requests so a background Neovim cannot move the focused pane.
  const edge = /^edge\.(left|down|up|right)\.(t[0-9a-z]+)$/.exec(command);
  if (edge) {
    if (focus.terminal === edge[2]) run("pane.go", { direction: edge[1] });
    return;
  }

  const keys = directionKeys.get(command);
  if (!keys) return;
  // The app's terminal list can lag a shell starting or leaving Neovim.
  // Ask the core on demand; don't reroute a key after the user changes focus.
  let terminal;
  try {
    const result = await hc(["get", focus.terminal, "--json"]);
    if (result.code !== 0) return;
    terminal = JSON.parse(result.stdout);
  } catch {
    return;
  }
  const current = focused();
  if (current?.pane !== focus.pane || current.terminal !== focus.terminal) return;
  if (runningNeovim(terminal)) {
    run("terminal.send_key", { keys, terminal: focus.terminal });
  } else {
    run("pane.go", { direction: command });
  }
}

/** Invisible command listener for navigation between Neovim and Herdr panes. */
export default class VimPaneNavigation extends View {
  init(_props, cx) {
    if (checking()) return;
    cx.spawn(async () => {
      for (;;) await navigateVimPane(await nextCommand());
    });
  }

  render() {
    return div().w(0).h(0);
  }
}
