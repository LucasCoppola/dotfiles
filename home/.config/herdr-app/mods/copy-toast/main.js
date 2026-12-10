import { View, div } from "gpui-kit";
import { checking, exec, notify, window } from "herdr";

// Linux: blocks until the Wayland clipboard changes, then prints the new text's
// character count. `wl-paste --watch` fires once for the current clipboard
// on start, so the first line is skipped. `timeout` bounds each wait so the
// watcher never outlives the app by long; the loop below starts a new one.
const WAIT_FOR_CLIPBOARD_CHANGE = `
exec 3< <(timeout 120 wl-paste --watch wc -m)
watcher=$!
read -r -u3 _ || exit 2
read -r -u3 chars || exit 3
kill "$watcher" 2>/dev/null
printf '%s\\n' "$chars"
`;

// macOS has no clipboard watch: poll the pasteboard's change count every 250 ms
// for up to 120 s, then print the new text's length (0 on timeout or non-text).
const WAIT_FOR_PASTEBOARD_CHANGE = `function run() {
  ObjC.import("AppKit");
  const pb = $.NSPasteboard.generalPasteboard;
  const start = pb.changeCount;
  for (let i = 0; i < 480; i++) {
    delay(0.25);
    if (pb.changeCount !== start) {
      const text = pb.stringForType($.NSPasteboardTypeString);
      return text.isNil() ? 0 : text.js.length;
    }
  }
  return 0;
}`;

const waitForClipboardChange = () =>
  window()?.platform === "macos"
    ? exec("osascript", ["-l", "JavaScript", "-e", WAIT_FOR_PASTEBOARD_CHANGE], { timeout: 130_000 })
    : exec("bash", ["-c", WAIT_FOR_CLIPBOARD_CHANGE], { timeout: 130_000 });

/** Invisible listener: toasts "Copied" when the clipboard changes while the
 *  Herdr window is focused (copy on select, Ctrl+Shift+C, OSC 52 from programs). */
export default class CopyToast extends View {
  init(_props, cx) {
    if (checking()) return;
    cx.spawn(async (cx) => {
      for (;;) {
        let result;
        try {
          result = await waitForClipboardChange();
        } catch {
          await cx.sleep(1000);
          continue;
        }
        if (result.code !== 0) {
          // 3 = the 120 s wait ended quietly; anything else means the watcher failed.
          if (result.code !== 3) await cx.sleep(5000);
          continue;
        }
        const chars = Number.parseInt(result.stdout.trim(), 10);
        if (!window()?.active || !(chars > 0)) continue;
        notify({
          title: "Copied",
          body: `${chars} character${chars === 1 ? "" : "s"}`,
          level: "success",
          timeout: 1500,
        });
      }
    });
  }

  render() {
    return div().w(0).h(0);
  }
}
