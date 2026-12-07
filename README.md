<div align="center">

# FocusLens

**Five lines in focus. Everything else melts into frosted glass.**

An Apple-style optical reading window for [Omarchy](https://omarchy.org) and Hyprland. Built for single-pane reading — drowning out noisy terminal output, AI agent logs, long docs, and Chrome PDFs so your eyes stay effortlessly anchored.

![FocusLens: a crisp 5-line squircle reading window cutting through smooth frosted glass](preview.png)

</div>

---

## Why FocusLens

Window dimmers fade *other* windows, which doesn't help when you're staring at one full-screen terminal, AI agent stream, or PDF. Browser reading rulers only work inside one browser and often wrap the screen in a distracting blue glow.

**FocusLens** sits cleanly at the Wayland compositor layer above every app on your desktop:

- **Works inside a single pane.** Frame just the 5 lines you're reading — pull the left edge right past a sidebar or dock (like Herdr's sidebar) and keep the rest softly frosted out.
- **Apple optical glass, zero blue aura.** A GPU GLSL continuous-curvature squircle shader with quintic C2 feathering, 8-bit anti-banding micro-dithering, an ultra-subtle top-lit glass hairline, and native Hyprland proportional backdrop blur.
- **120Hz silky smooth Glide Mode.** Terminals snap whole rows when scrolled. In FocusLens's default **Glide** mode, your scroll wheel or trackpad glides the frosted glass window itself over *motionless* text via a VSync-locked `FrameAnimation` exponential damper — and automatically turns the page when you push past the bottom edge.
- **100% click-through while reading.** Type, select text, copy, and click links straight through the cutout without losing focus.
- **Remembered per app.** Your Herdr column, Chrome PDF width, and terminal layout are saved automatically per Hyprland window class and restored whenever you hop back in.
- **Zero-config & non-destructive.** Installs without editing `~/.config/hypr/hyprland.lua`. Global shortcuts are opt-in and skip any binding you already use; temporary scroll and blur settings restore your exact baseline on off, disable, unload, or Hyprland reload.

## Install

Requires Omarchy 4+ (`omarchy-shell`, Hyprland 0.56+ with Lua config). Uses only built-in Omarchy tools (`hyprctl`, `jq`) with no extra packages or elevated privileges.

```sh
omarchy plugin add https://github.com/Jakeelamb/omarchy-focuslens --enable
```

FocusLens adds its icon to the right side of your bar and works immediately by clicking the icon.

## Controls

### Hop in and out

| Action | How |
|---|---|
| Toggle FocusLens on / off | Left-click the bar icon (or **`SUPER + R`** once shortcuts are enabled) |
| Quick close on screen | Hover the top pill above the cutout → click **`×`** (or double-click the top pill) |
| Open settings popover | Right-click the bar icon |

### Opt-in global shortcuts

FocusLens does not overwrite or unbind your existing shortcuts. Enable default shortcuts anytime from the bar popover (**Default shortcuts (Super+R)**) or via IPC:

```sh
omarchy-shell focuslens shortcuts on
```

When enabled, FocusLens inspects `hyprctl binds -j`, binds only unoccupied combinations (`SUPER + R`, `SUPER + SHIFT + R`, `SUPER + SHIFT + ALT + R`, `SUPER + SHIFT + Scroll`, `SUPER + CTRL + Scroll`), and unbinds only the exact keys it added when turned off or unloaded. If bare `mouse_down`/`mouse_up` is already bound by your config, Glide mode preserves those bindings and falls back cleanly to Slow Text mode.

### Resize and frame any column

- **Direct edge handles (in Reading Mode):** Four whisper-quiet glass pills sit just outside the top, bottom, left, and right edges (the interior stays 100% click-through).
  - Drag **Left / Right** pills inward to exclude sidebars or docks.
  - Drag **Bottom** pill to change line height.
  - Drag **Top** pill to move the cutout, or click it to enter Adjust Mode.
- **Adjust & Draw Mode** (click top pill, popover **Adjust / Draw**, or `SUPER + SHIFT + R` when shortcuts are enabled):
  - **Drag outside** the existing box to sweep-draw a brand-new focus rectangle over any text column.
  - Drag any edge or corner to fine-tune.
  - Keyboard: `h/j/k/l` or arrow keys move (`Ctrl` for 4px steps), `Shift + Arrows` resize, `1–4` jump to `3 / 5 / 8 / 12` lines, `S` snaps to the active pane, `B` toggles Box/Band, `Z` restores your previous layout, `Enter` locks in, `Q` turns FocusLens off.
- **Snap to active pane:** Popover **Snap to pane**, `S` in Adjust Mode, or `SUPER + SHIFT + ALT + R` (when shortcuts are enabled).

### Smooth reading scroll

| Key | Action |
|---|---|
| **Scroll wheel / trackpad** (Glide mode, default) | Glides the focus window smoothly at 120Hz over motionless text when bare wheel bindings are free; pushing 3 ticks past bottom/top turns the page automatically |
| **`ALT + Scroll`** | Scrolls the underlying app directly while in Glide mode |
| **`SUPER + SHIFT + Scroll`** (opt-in shortcut) | Glides the focus window up / down from anywhere |
| **`SUPER + CTRL + Scroll`** (opt-in shortcut) | Grows / shrinks focus window height by ~1 line from anywhere |

In the bar popover (right-click the icon), you can switch live between:

- **Glide lens** — 120Hz optical glass glides over motionless text (ideal for terminals, Herdr, and dense logs). Captures your current `binds:scroll_event_delay` and restores it cleanly when FocusLens exits or unloads.
- **Slow text** — keeps the lens stationary and scales Hyprland's `input:scroll_factor`, `input:touchpad:scroll_factor`, and per-window terminal overrides down to your chosen reading speed (`8%–100%`), restoring your exact baseline on off, disable, unload, or reload.

## IPC

Control FocusLens from scripts or your own `~/.config/hypr/bindings.lua` with `omarchy-shell`:

```sh
omarchy-shell focuslens toggle
omarchy-shell focuslens adjust
omarchy-shell focuslens snap
omarchy-shell focuslens restore
omarchy-shell focuslens shortcuts on|off|toggle
omarchy-shell focuslens mode box|band|toggle
omarchy-shell focuslens lines 5
omarchy-shell focuslens scrollMode glide|slow|toggle
omarchy-shell focuslens scrollSpeed 30
omarchy-shell focuslens dim 64
omarchy-shell focuslens feather 32
omarchy-shell focuslens blur on|off|toggle
omarchy-shell focuslens follow on|off|toggle
omarchy-shell focuslens status
```

## Optional Hyprland customization

FocusLens works without editing any Hyprland files. To bind custom keys or persistent blur settings in your own Hyprland Lua config, either bind `omarchy-shell -q focuslens toggle` in `~/.config/hypr/bindings.lua` or copy [examples/focuslens.lua](examples/focuslens.lua) to `~/.config/hypr/focuslens.lua` and load it with `require("hypr.focuslens")`.

## Uninstall

```sh
omarchy plugin remove io.github.jakeelamb.focuslens
```

When disabled or removed, FocusLens unbinds only the shortcuts it added and restores your original Hyprland scroll and blur settings. Optional persisted layouts live in `~/.local/state/focuslens/state.json` and can be deleted if no longer needed.

## Development & Tests

FocusLens is written in QML, GLSL, JavaScript, and Hyprland Lua.

```sh
/usr/lib/qt6/bin/qsb --qt6 -o shaders/veil.frag.qsb shaders/veil.frag
node tests/test_model.mjs
lua tests/test_hypr.lua
omarchy plugin validate .
```

## License

[MIT](LICENSE)
