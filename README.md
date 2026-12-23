<div align="center">

<img src=".github/assets/logo.svg" alt="" width="96" />

# .dotfiles

**Rosé Pine rice on dwl · Wayland · CachyOS**

[![CachyOS](https://img.shields.io/badge/CachyOS-191724?style=for-the-badge&logo=archlinux&logoColor=9ccfd8)](https://cachyos.org)
[![dwl](https://img.shields.io/badge/dwl-191724?style=for-the-badge&logo=wayland&logoColor=ebbcba)](https://codeberg.org/dwl/dwl)
[![Rosé Pine](https://img.shields.io/badge/Ros%C3%A9_Pine-191724?style=for-the-badge)](https://rosepinetheme.com)
[![Neovim](https://img.shields.io/badge/Neovim-191724?style=for-the-badge&logo=neovim&logoColor=31748f)](https://neovim.io)
[![fish](https://img.shields.io/badge/fish-191724?style=for-the-badge)](https://fishshell.com)

[![Stars](https://img.shields.io/github/stars/k1enn/dotfiles?style=flat-square&color=c4a7e7&labelColor=191724)](https://github.com/k1enn/dotfiles/stargazers)
[![Last commit](https://img.shields.io/github/last-commit/k1enn/dotfiles?style=flat-square&color=ebbcba&labelColor=191724)](https://github.com/k1enn/dotfiles/commits)
[![Repo size](https://img.shields.io/github/repo-size/k1enn/dotfiles?style=flat-square&color=9ccfd8&labelColor=191724)](https://github.com/k1enn/dotfiles)

</div>

<img src=".github/assets/htop.png" alt="Floating htop over the snow night wallpaper" width="100%" />

<details>
<summary><b>More screenshots</b></summary>
<br />
<img src=".github/assets/notifications.png" alt="swaync notification panel" width="100%" />
</details>

## Palette

<img src=".github/assets/palette.svg" alt="Rosé Pine accents: love, gold, rose, pine, foam, iris" width="100%" />

## Setup

| Part | Tool |
|------|------|
| OS | [CachyOS](https://cachyos.org) |
| Compositor | [dwl](https://codeberg.org/dwl/dwl) (patched, built from `.local/src/dwl`) |
| Bar | dwl bar + `dwl-status.sh` (clickable blocks) |
| Terminal | [foot](https://codeberg.org/dnkl/foot) |
| Shell | [fish](https://fishshell.com) |
| Editor | [Neovim](https://neovim.io) ([LazyVim](https://www.lazyvim.org)) |
| Launcher | [walker](https://github.com/abenz1267/walker) + [elephant](https://github.com/abenz1267/elephant), [fuzzel](https://codeberg.org/dnkl/fuzzel) for menus |
| Notifications | [swaync](https://github.com/ErikReider/SwayNotificationCenter) |
| Lock | [swaylock](https://github.com/swaywm/swaylock) |
| Wallpaper | [swaybg](https://github.com/swaywm/swaybg) |
| Font | [Geist Mono](https://vercel.com/font) |
| Theme | [Rosé Pine](https://rosepinetheme.com) |

## Install

```sh
sudo pacman -S --needed stow
git clone git@github.com:k1enn/dotfiles.git ~/.dotfiles
cd ~/.dotfiles

# packages
sudo pacman -S --needed - < packages-pacman.txt
yay -S --needed - < packages-aur.txt

# link configs into $HOME
stow .

# build dwl (installs to ~/.local/bin)
make -C .local/src/dwl install
```

## Layout

```
.config/      app configs (fish, foot, nvim, walker, swaync, swaylock, fuzzel)
.local/bin/   scripts (status bar, menus, screenshots)
.local/src/   dwl source with patches
etc/          system files (udev, ananicy, scx_loader)
packages-*    pacman and AUR package lists
```

System files (udev rules, ananicy rules, scx_loader) live in `etc/` and are copied by hand.

## Keybindings

`MOD` = Super. Press `MOD+/` for a searchable cheatsheet. Source: [`config.def.h`](.local/src/dwl/config.def.h).

<details>
<summary><b>Apps</b></summary>

| Key | Action |
|-----|--------|
| `MOD+Return` | Terminal (foot) |
| `MOD+Space` | App launcher (walker) |
| `MOD+Shift+B` | Browser (helium) |
| `MOD+Shift+E` | File manager (nautilus) |
| `MOD+Shift+D` | Docker TUI (lazydocker) |
| `MOD+/` | Hotkey cheatsheet |
| `MOD+O` | Monitor menu |
| `MOD+A` | Power profile menu |
| `MOD+R` | Refresh rate menu |
| `MOD+Shift+V` | Clipboard history |
| `MOD+Shift+S` | Region screenshot to clipboard |
| `MOD+Shift+N` | Notification panel |
| `MOD+Shift+X` | Lock screen |
| `MOD+Shift+C` | Toggle idle auto lock |
| `Ctrl+Shift+Esc` | Reboot / shutdown menu |

</details>

<details>
<summary><b>Windows</b></summary>

| Key | Action |
|-----|--------|
| `MOD+J` / `MOD+K` | Focus next / previous |
| `MOD+Shift+J` / `MOD+Shift+K` | Move window down / up the stack |
| `MOD+H` / `MOD+L` | Shrink / grow master area |
| `MOD+Shift+Return` | Promote to master |
| `MOD+Q` | Kill window |
| `MOD+Shift+Space` | Toggle floating |
| `MOD+E` | Toggle fullscreen |
| `MOD+T` / `MOD+F` / `MOD+M` | Tile / floating / monocle |
| `MOD+G` | Toggle gaps |
| `MOD+B` | Toggle bar |

</details>

<details>
<summary><b>Tags & monitors</b></summary>

| Key | Action |
|-----|--------|
| `MOD+1..9` | View tag |
| `MOD+Ctrl+1..9` | Add / remove tag from view |
| `MOD+Shift+1..9` | Move window to tag |
| `MOD+Ctrl+Shift+1..9` | Toggle tag on window |
| `MOD+0` | View all tags |
| `MOD+Shift+0` | Window on all tags |
| `MOD+Tab` | Last tag |
| `MOD+,` / `MOD+.` | Focus monitor left / right |
| `MOD+Shift+<` / `MOD+Shift+>` | Move window to monitor left / right |

</details>

<details>
<summary><b>Fn row (Alt)</b></summary>

| Key | Action |
|-----|--------|
| `Alt+F4` | Next keyboard RGB mode |
| `Alt+F5` | Next power profile |
| `Alt+F6` | Region screenshot |
| `Alt+F9` | Monitor menu |
| `Alt+F10` | Toggle touchpad |
| `Alt+F11` | Lock and suspend |

Media keys work with no modifier: volume, mute, mic mute, brightness.

</details>

<details>
<summary><b>Mouse</b></summary>

| Where | Action |
|-------|--------|
| Tag | Left view · Right toggle · `MOD`+Left move window · `MOD`+Right toggle tag |
| Layout symbol | Left tile · Right monocle |
| Title | Middle promote to master |
| Status | Left / Right block action · Middle terminal |
| Window | `MOD`+Left move · `MOD`+Right resize · `MOD`+Middle float |

</details>

<details>
<summary><b>Session</b></summary>

| Key | Action |
|-----|--------|
| `MOD+Shift+Q` | Quit dwl |
| `Ctrl+Alt+Backspace` | Quit dwl |
| `Ctrl+Alt+F1..F12` | Switch VT |

</details>

<div align="center">
<sub>Colors by <a href="https://rosepinetheme.com">Rosé Pine</a></sub>
</div>
