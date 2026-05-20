# hyprland-cachyos-setup

Script idempotente que monta um **Hyprland + Waybar completo** no CachyOS, com atalhos estilo Omarchy customizados, scripts auxiliares (power menu, theme switcher pywal, net monitor), e pacotes de gaming pré-configurados.

Baseado em troubleshooting real — cada peça tem motivo concreto, não é cargo-cult.

## O que aplica

### Pacotes (pacman)

| Categoria | Pacotes |
|---|---|
| Window manager | `hyprland`, `waybar` |
| Apps | `kitty`, `dolphin`, `mako`, `fuzzel`, `awww` |
| Sistema | `polkit-kde-agent`, `brightnessctl`, `playerctl`, `pipewire`, `wireplumber`, `pavucontrol` |
| Clipboard/screenshot | `wl-clipboard`, `grim`, `slurp`, `hyprpicker` |
| Theming | `python-pywal` |
| Gaming | `gamemode`, `lib32-gamemode`, `mangohud`, `lib32-mangohud`, `protonup-qt` |

> `brave-origin-nightly` é AUR — instale separado com `paru -S brave-origin-nightly`, ou troque a variável `BROWSER` no topo do script.

### Hyprland config

- **Monitor** (resolução, refresh, posição — variáveis no topo do script)
- **VRR** habilitado (`vrr = 2`, fullscreen-only — evita flicker no desktop)
- **Teclado ABNT2** com `compose:caps`
- **Tema dark** Qt/GTK (Catppuccin Mocha Mauve)
- **Autostart** completo (polkit, awww-daemon, mako, waybar, theme-next)
- **~30+ atalhos Omarchy-style** customizados (lista completa abaixo)

### Waybar

- Layout pywal-themed
- Módulos: workspaces, window, clock, CPU, memória, rede (custom), bateria, áudio, tray, **botão ⏻ power**
- Espaçamentos ajustados (8px nas bordas)

### Scripts em `~/.local/bin/`

| Script | O que faz |
|---|---|
| `power-menu` | Menu fuzzel: Shutdown / Reboot / Suspend / Logout |
| `theme-next` | Random wallpaper de `~/Pictures/Wallpapers/` + pywal + reload waybar/mako |
| `waybar-net-bars` | Indicador de tráfego de rede (download/upload) com barras unicode |

## Atalhos (Omarchy-style)

### Apps

| Atalho | Ação |
|---|---|
| `SUPER + Return` | Terminal (kitty) |
| `SUPER + SHIFT + Return` | Browser |
| `SUPER + SHIFT + F` | File manager (dolphin) |
| `SUPER + SHIFT + B` | Browser |
| `SUPER + SPACE` | Launcher (fuzzel) |

### Janelas

| Atalho | Ação |
|---|---|
| `SUPER + W` | Fecha janela ativa |
| `CTRL + ALT + DELETE` | Kill (forçado) |
| `SUPER + J` | Toggle split |
| `SUPER + P` | Pseudo |
| `SUPER + T` | Toggle floating |
| `SUPER + F` | Fullscreen |
| `SUPER + CTRL + F` | Fullscreen state |
| `SUPER + ALT + F` | Fullscreen alt |
| `SUPER + setas` | Muda foco |
| `SUPER + SHIFT + setas` | Move janela |

### Workspaces

| Atalho | Ação |
|---|---|
| `SUPER + 1..0` | Vai pra workspace 1..10 |
| `SUPER + SHIFT + 1..0` | Move janela pra workspace 1..10 |
| `SUPER + SHIFT + ALT + 1..0` | Move janela pra workspace silenciosamente |
| `SUPER + TAB` | Próxima workspace |
| `SUPER + SHIFT + TAB` | Workspace anterior |
| `SUPER + CTRL + TAB` | Workspace anterior (toggle) |
| `SUPER + S` | Scratchpad toggle |
| `SUPER + ALT + S` | Move janela pro scratchpad |

### Multi-monitor

| Atalho | Ação |
|---|---|
| `SUPER + SHIFT + ALT + setas` | Move workspace atual entre monitores |
| `CTRL + ALT + TAB` | Próximo monitor |
| `CTRL + ALT + SHIFT + TAB` | Monitor anterior |

### Grupos (tabs)

| Atalho | Ação |
|---|---|
| `SUPER + G` | Toggle group |
| `SUPER + ALT + G` | Move out of group |
| `SUPER + ALT + setas` | Move into group |
| `SUPER + ALT + TAB` | Próxima janela no grupo |
| `SUPER + CTRL + setas` | Muda janela ativa do grupo |

### Resize (com `-` e `=`)

| Atalho | Ação |
|---|---|
| `SUPER + -/=` | Resize horizontal ±100px |
| `SUPER + SHIFT + -/=` | Resize vertical ±100px |
| `SUPER + ALT + -/=` | Fine resize ±25px |
| `SUPER + CTRL + -/=` | Big resize ±300px |

### Copy/paste universal (estilo Omarchy)

| Atalho | Ação |
|---|---|
| `SUPER + C` | Copy (envia `CTRL+Insert` pra janela ativa) |
| `SUPER + V` | Paste (envia `SHIFT+Insert`) |
| `SUPER + X` | Cut (envia `CTRL+X`) |

### Mídia

| Atalho | Ação |
|---|---|
| `XF86AudioRaise/LowerVolume` | Volume ±5% |
| `XF86AudioMute` | Mute |
| `XF86AudioMicMute` | Mute mic |
| `XF86AudioNext/Prev/Play/Pause` | playerctl |
| `XF86MonBrightnessUp/Down` | Brilho ±5% |

### Screenshots

| Atalho | Ação |
|---|---|
| `PRINT` | Captura região (clipboard) |
| `SHIFT + PRINT` | Captura fullscreen (clipboard) |
| `SUPER + PRINT` | Color picker (hyprpicker) |

### Tema

| Atalho | Ação |
|---|---|
| `SUPER + CTRL + SPACE` | Próximo tema (random wallpaper + pywal) |
| `SUPER + SHIFT + SPACE` | Toggle waybar |

### Sistema

| Atalho | Ação |
|---|---|
| `SUPER + CTRL + Q` | Sai do Hyprland |
| `SUPER + ESC` | Power menu (Shutdown / Reboot / Suspend / Logout) |

### Mouse

| Atalho | Ação |
|---|---|
| `SUPER + scroll` | Muda workspace |
| `SUPER + LMB` (drag) | Move janela |
| `SUPER + RMB` (drag) | Resize janela |

## Como usar

```bash
git clone https://github.com/duarte-gui/hyprland-cachyos-setup.git
cd hyprland-cachyos-setup
```

**Antes de rodar**, edite as variáveis no topo de `setup.sh`:

```bash
MONITOR_NAME="HDMI-A-1"        # nome do output (veja com `hyprctl monitors`)
MONITOR_RES="1920x1080"
MONITOR_HZ="119.88"            # confira modos disponíveis
MONITOR_POS="0x0"
MONITOR_SCALE="1"

TERMINAL="kitty"
FILE_MANAGER="dolphin"
BROWSER="brave-origin-nightly"
MENU="fuzzel"
```

Depois:

```bash
bash setup.sh
```

O script:

- Faz **backup** completo em `~/.config-backup-<timestamp>/` antes de mexer em qualquer arquivo
- É **idempotente** — usa markers em cada arquivo (linha 1 do `hyprland.conf`, presença de `"custom/power"` na waybar) pra detectar se já foi aplicado
- **Cria, não modifica** — escreve os arquivos de config completos. Não tenta mergear com customizações existentes (o backup salva o que tinha antes).

## Pós-instalação

1. **Wallpapers**: coloque imagens em `~/Pictures/Wallpapers/`. O `theme-next` no autostart escolhe uma random e gera a paleta pywal.

2. **Steam launch options** (por jogo, configure no Steam UI → Properties → Launch Options):

   ```
   PROTON_LOG=1 VKD3D_CONFIG=dxr,dxr11 gamemoderun mangohud %command%
   ```

3. **GE-Proton** (necessário pra raytracing em vários jogos modernos):

   ```
   protonup-qt
   ```

   Abre a GUI, escolhe a versão mais recente do GE-Proton, instala. Depois no Steam: `<jogo> → Properties → Compatibility → Force the use of a specific Steam Play compatibility tool → GE-Proton X-XX`.

4. **Jogos Capcom RE Engine com RT bloqueado no Linux** (ex: Pragmata):

   Adicione `/WineDetectionEnabled:False` ao fim das launch options.
   Cuidado: causa freeze em drivers NVIDIA 595.x devido a incompatibilidade conhecida mesa/vkd3d.

## Reverter

Os backups têm o estado original:

```bash
ls ~/.config-backup-*/
```

Pra restaurar:

```bash
cp -a ~/.config-backup-<timestamp>/.config/* ~/.config/
cp -a ~/.config-backup-<timestamp>/.local/bin/* ~/.local/bin/
```

## Compatibilidade

- **Testado em**: CachyOS, Hyprland 0.55+, Waybar com pywal theming, teclado ABNT2
- **Deve funcionar em**: Arch Linux e derivados (alguns pacotes podem ter nomes diferentes em outras distros)
- **Não testado em**: outros compositores Wayland (KDE, GNOME, Sway), distros não-Arch

## Licença

[Unlicense](LICENSE) (domínio público). Faça o que quiser.
