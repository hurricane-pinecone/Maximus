# Maximus

An [Omarchy](https://omarchy.org/) shell plugin for bringing back minimized windows. Press a key and a picker opens, showing a live preview of every minimized window. Pick one and it returns to the workspace in front of you, focused and on top. If only one window is minimized, there's nothing to pick, so the shortcut brings it straight back without opening the picker.

It works with Omarchy's own minimize: **Super + M** (or the minimize button) sends a window to the dock, and Maximus lets you get it back without reaching for the mouse.

![The Maximus picker showing three minimized windows with live previews](assets/screenshot.png)

## Requirements

- Omarchy 4.6 or later (the Lua Hyprland config and the Quickshell-based Omarchy shell)

## Installation

```bash
omarchy plugin add https://github.com/hurricane-pinecone/Maximus.git --enable
```

Omarchy warns that plugins run unsandboxed and asks you to confirm before it clones anything. It then installs the plugin to `~/.config/omarchy/plugins/maximus/` and enables it in `~/.config/omarchy/shell.json`. Add `--yes` to skip the prompt, for example in a script.

<details>
<summary>Manual install</summary>

```bash
git clone https://github.com/hurricane-pinecone/Maximus.git ~/.config/omarchy/plugins/maximus
omarchy-shell shell rescanPlugins
omarchy plugin enable maximus
```

</details>

## Setup: add a keybinding

Maximus doesn't bind a key itself. To open it, add this line to `~/.config/hypr/bindings.lua`:

```lua
o.bind("SUPER + ALT + M", "Minimized windows", { panel = "maximus" })
```

Hyprland reloads on save. Run `hyprctl configerrors` to make sure the line was accepted. Any free key combination works, and `omarchy menu keybindings --print` lists the ones already taken.

You can also open the picker from a script or another tool:

```bash
omarchy-shell shell toggle maximus '{}'
```

## Usage

| Key | Action |
| --- | --- |
| ← → | Move left / right |
| ↑ ↓ | Move up / down a row |
| Tab / Shift+Tab | Next / previous window |
| Home / End | First / last window |
| Return / Space | Restore the selected window |
| 1–9 | Restore that window directly |
| Esc | Close the picker |

The picker follows your Omarchy theme: it uses the same colors and fonts as the Omarchy menu.

## Updating and removing

```bash
omarchy plugin update maximus
omarchy plugin remove maximus
```

If you remove it, also delete the keybinding from `~/.config/hypr/bindings.lua`.

## Troubleshooting

- **The key does nothing:** check that the plugin is enabled with `omarchy plugin list`, and that the binding loaded with `hyprctl configerrors`.
- **Changes to the QML don't show up:** run `omarchy restart shell`.

## License

[MIT](LICENSE)
