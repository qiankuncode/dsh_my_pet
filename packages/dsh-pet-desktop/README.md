# DSH Pet (desktop companion)

A tiny macOS app that keeps a pixel pet floating above other applications, always on top,
with the Harness task list stacked right above it.

## What it shows

- **Task list** — always visible above the pet, one row per task: status mark, Session
  title, state (and elapsed time while running). No collapsing into a single line.
  - `●` running, `!` needs your answer/approval, `✓` completed, `·` idle.
  - All active tasks are listed; completed rows stay until you dismiss them.
- **Completion** — when a task finishes, the pet does a pronounced two-hop bounce with
  sparkles, and the row stays green with `已完成 ✕`.
- **Dismiss** — click a completed row (or use *清除已完成* in the menu) to acknowledge it.
  The completion is remembered as dismissed and will not come back for that same finished
  turn; if the Session runs again and finishes later, it shows up again.
- **Working frame** — the sprite switches to a second frame per species while running.
- **Disk monitor** — a footer row in the task panel shows the startup volume:
  `磁盘 97% 已用 · 剩 16 GB / 494 GB`. It refreshes every 30 seconds.
  - Below 20 GiB free the row turns orange (`空间不足`), below 8 GiB red
    (`空间严重不足`), and the pet does a short alert hop when the level worsens.
  - `--disk-probe` prints the raw total/free bytes without starting the UI.
- **Memory monitor** — a second footer row right below the disk row shows the machine's
  physical memory: `内存 62% 已用 · 9.97 GB / 16 GB`. It refreshes every 10 seconds.
  - At 80% used the row turns orange (`内存偏高`), at 90% red (`内存紧张`), and the
    pet does the same short alert hop when the level worsens.
  - "Used" follows Activity Monitor's Memory Used: anonymous (internal minus purgeable)
    + wired + compressed pages from `host_statistics64`; swap is not included. Sizes use
    1024-based units.
  - `--memory-probe` prints the raw total/used bytes without starting the UI.
- **CPU monitor** — a third footer row below the memory row shows machine-wide CPU usage:
  `CPU 23% 使用 · 10 核`. It refreshes every 5 seconds.
  - At 80% the row turns orange (`CPU 偏高`), at 90% red (`CPU 紧张`), and the pet does
    the same short alert hop when the level worsens.
  - Usage is the busy tick delta (every state except idle) over the total tick delta,
    summed across all cores from `host_processor_info`. The first sample only seeds the
    baseline, so the row appears after the first refresh.
  - `--cpu-probe` takes two samples 0.5s apart and prints `usage=<percent> cores=<n>`.
- When DeepSeek Harness is not running the list shows `· DSH 未运行`.

## Data flow

```
DeepSeek Harness Host  --(~/.dsh/pet/status.json every 500ms)-->  DSH Pet.app
```

The `@local/dsh-pet` plugin (`../dsh-pet/bridge.js`) snapshots live Sessions with
`sessionController.state` / `sessions` / `sessionTitle` and writes the file. The app polls
that file; there is no port, token, or network API.

Completed tasks are held in the app's memory and UserDefaults when the bridge stops
reporting them, so they remain on screen until dismissed. The list survives an app restart;
it is cleared when Harness goes offline.

## Build and run

```bash
./build.sh
open "dist/DSH Pet.app"
```

`build.sh` extracts the 20x20 sprite grids from the retired web pet
(`../dsh-pet/legacy/client.js`) into `Contents/Resources/sprites.json`, compiles
`Sources/main.swift` with `swiftc`, and ad-hoc signs the bundle. Requires the Xcode command
line tools; no Xcode project or third-party runtime.

To keep it around, move `DSH Pet.app` to `/Applications` and add it to **System Settings →
General → Login Items**. The app has no Dock icon; it lives in the menu bar (paw icon).

## Controls

| Action | Result |
| --- | --- |
| Drag the pet | Move the floating window; the list and position follow |
| Click / right-click the pet | Menu: avatars, clear completed, reset position, hide, quit |
| Click a completed row | Acknowledge / dismiss it |
| **⌥⌘P** (global) | Show / hide the pet from any app |
| Menu bar paw | Show (`显示宠物`), hide, clear completed, reset position, quit |

## Getting the pet back

- Press **⌥⌘P** anywhere — it toggles the pet without needing the menu bar.
- Or click the paw icon in the menu bar → **显示宠物**. The icon can be pushed out of
  sight by the notch when the menu bar is crowded; the shortcut always works.
- Or quit and reopen `DSH Pet.app`: `hidden` is not persisted, so a fresh launch shows the pet.

## Notes

- macOS 13+; the windows sit at the `.statusBar` level with `.canJoinAllSpaces` and
  `.fullScreenAuxiliary`, so they stay above normal windows and join full-screen spaces.
- The task list is a separate panel; clicking a completed row dismisses it, everything else
  in the list is read-only.
- Debug logging is off unless `DSH_PET_DEBUG=1` is set.
- `--render <path>` renders the pet view offscreen to a PNG for visual self-checks;
  `--render-list <path>` does the same for the task panel with all three footer rows.
  Set `DSH_PET_RENDER_TONE=1` or `2` to preview the warning colors.
