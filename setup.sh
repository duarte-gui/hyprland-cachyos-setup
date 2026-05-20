#!/usr/bin/env bash
#
# setup.sh — Hyprland/Waybar setup completo (Omarchy-style customizado)
#
# Configurações aplicadas:
#   - Monitor (variáveis editáveis no topo)
#   - VRR (vrr=2, fullscreen-only)
#   - Teclado ABNT2 com compose:caps
#   - Tema dark Qt/GTK (Catppuccin Mocha Mauve)
#   - Power menu (SUPER+ESC + botão na waybar)
#   - ~30 atalhos Omarchy-style (workspaces, foco, resize, grupos, mídia, etc.)
#   - Universal copy/paste (SUPER+C/V/X via sendshortcut)
#   - Screenshots (PRINT, SHIFT+PRINT, SUPER+PRINT)
#   - Waybar com módulos pywal-themed (workspaces, clock, cpu, mem, bat, net, audio, power)
#   - Scripts auxiliares: power-menu, theme-next (pywal), waybar-net-bars
#
# IDEMPOTENTE: faz backup antes de qualquer modificação.
# Markers em cada arquivo detectam se o setup já foi aplicado.
#
# REQUISITOS: CachyOS (ou Arch derivado) sem Hyprland configurado.

set -euo pipefail

#=========================================
# Configuração — edite antes de rodar em hardware diferente
#=========================================
MONITOR_NAME="HDMI-A-1"
MONITOR_RES="1920x1080"
MONITOR_HZ="119.88"
MONITOR_POS="0x0"
MONITOR_SCALE="1"

TERMINAL="kitty"
FILE_MANAGER="dolphin"
BROWSER="brave-origin-nightly"   # AUR — instalar separado se não tiver
MENU="fuzzel"
#=========================================

[[ $EUID -eq 0 ]] && { echo "Não rode como root — o script chama sudo quando precisa."; exit 1; }

c_log()  { printf "\033[1;32m==>\033[0m %s\n" "$*"; }
c_skip() { printf "\033[1;33m--\033[0m %s (já aplicado, pulando)\n" "$*"; }
c_warn() { printf "\033[1;31m!!\033[0m %s\n" "$*"; }

#-----------------------------------------------------------
# 1) Pacotes oficiais (pacman)
#-----------------------------------------------------------
c_log "Instalando pacotes oficiais..."
sudo pacman -S --needed --noconfirm \
    hyprland waybar \
    kitty dolphin mako fuzzel awww \
    polkit-kde-agent \
    brightnessctl playerctl \
    pipewire wireplumber pavucontrol \
    wl-clipboard grim slurp hyprpicker \
    python-pywal \
    gamemode lib32-gamemode \
    mangohud lib32-mangohud \
    protonup-qt \
    git

c_warn "Pacotes AUR (instale manualmente com paru/yay se quiser):"
echo "    - brave-origin-nightly (browser nightly)"

#-----------------------------------------------------------
# 2) Backup dos configs existentes
#-----------------------------------------------------------
TS=$(date +%Y%m%d-%H%M%S)
BACKUP="$HOME/.config-backup-$TS"
mkdir -p "$BACKUP"
for f in ~/.config/hypr/hyprland.conf \
         ~/.config/waybar/config.jsonc \
         ~/.config/waybar/style.css \
         ~/.local/bin/power-menu \
         ~/.local/bin/theme-next \
         ~/.local/bin/waybar-net-bars; do
    if [[ -f $f ]]; then
        rel="${f#$HOME/}"
        mkdir -p "$BACKUP/$(dirname "$rel")"
        cp -a "$f" "$BACKUP/$rel"
    fi
done
c_log "Backup salvo em $BACKUP"

#-----------------------------------------------------------
# 3) Scripts em ~/.local/bin
#-----------------------------------------------------------
mkdir -p ~/.local/bin

# 3a) power-menu
if [[ ! -f ~/.local/bin/power-menu ]]; then
    c_log "Criando ~/.local/bin/power-menu..."
    cat > ~/.local/bin/power-menu <<'POWERMENU'
#!/usr/bin/env bash
choice=$(printf "⏻  Shutdown\n  Reboot\n  Suspend\n  Logout" \
    | fuzzel --dmenu --prompt "Power: " --lines 4 --width 20)

case "$choice" in
    *Shutdown*) systemctl poweroff ;;
    *Reboot*)   systemctl reboot ;;
    *Suspend*)  systemctl suspend ;;
    *Logout*)   hyprctl dispatch exit ;;
esac
POWERMENU
    chmod +x ~/.local/bin/power-menu
else
    c_skip "power-menu"
fi

# 3b) theme-next (pywal + awww + mako + waybar)
if [[ ! -f ~/.local/bin/theme-next ]]; then
    c_log "Criando ~/.local/bin/theme-next..."
    cat > ~/.local/bin/theme-next <<'THEMENEXT'
#!/usr/bin/env bash
# theme-next [path]
#   Sem argumento: escolhe um wallpaper aleatório de ~/Pictures/Wallpapers.
#   Com argumento: usa o arquivo informado.
# Gera paleta pywal, troca o wallpaper via awww, atualiza waybar e mako.

set -euo pipefail

wp_dir="${HOME}/Pictures/Wallpapers"

if [[ $# -gt 0 ]]; then
    wallpaper="$1"
else
    wallpaper="$(find -L "$wp_dir" -type f \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' \) | shuf -n1)"
fi

[[ -f "$wallpaper" ]] || { echo "wallpaper not found: $wallpaper" >&2; exit 1; }

# Garante awww-daemon rodando
if ! pgrep -x awww-daemon >/dev/null; then
    awww-daemon >/dev/null 2>&1 &
    sleep 0.3
fi

# Aplica wallpaper
awww img "$wallpaper" --transition-type any --transition-duration 1 >/dev/null 2>&1 || awww img "$wallpaper" >/dev/null 2>&1

# Gera paleta (sem mexer no wallpaper, terminais ou outros reloads)
wal -i "$wallpaper" -n -e -s -t -q

# Atualiza mako
if [[ -f "$HOME/.cache/wal/colors-mako" ]]; then
    cp "$HOME/.cache/wal/colors-mako" "$HOME/.config/mako/config"
    pgrep -x mako >/dev/null && makoctl reload || true
fi

# Recarrega waybar
pkill -SIGUSR2 waybar 2>/dev/null || true

echo "tema aplicado: $(basename "$wallpaper")"
THEMENEXT
    chmod +x ~/.local/bin/theme-next
else
    c_skip "theme-next"
fi

# 3c) waybar-net-bars (módulo custom da waybar)
if [[ ! -f ~/.local/bin/waybar-net-bars ]]; then
    c_log "Criando ~/.local/bin/waybar-net-bars..."
    cat > ~/.local/bin/waybar-net-bars <<'NETBARS'
#!/usr/bin/env bash
# Outputs waybar JSON with unicode bars for net download/upload rate.
# Uses /sys delta between invocations stored in a state file.

STATE=/tmp/waybar-net-$USER.state

IFACE=$(ip -o -4 route get 1.1.1.1 2>/dev/null | awk '{for(i=1;i<=NF;i++) if($i=="dev"){print $(i+1); exit}}')
if [[ -z "$IFACE" || ! -e "/sys/class/net/$IFACE" ]]; then
  printf '{"text":"","tooltip":"sem conexão","class":"disconnected"}\n'
  rm -f "$STATE"
  exit
fi

read -r RX < "/sys/class/net/$IFACE/statistics/rx_bytes"
read -r TX < "/sys/class/net/$IFACE/statistics/tx_bytes"
NOW=$(date +%s%N)
IFACE_HASH=$(printf '%s' "$IFACE" | cksum | awk '{print $1}')

RX_RATE=0
TX_RATE=0
if [[ -f "$STATE" ]]; then
  LAST_RX=0; LAST_TX=0; LAST_NS=0; LAST_IFACE=0
  # shellcheck source=/dev/null
  source "$STATE"
  DT_NS=$((NOW - LAST_NS))
  if (( DT_NS > 0 && LAST_IFACE == IFACE_HASH )); then
    DRX=$((RX - LAST_RX))
    DTX=$((TX - LAST_TX))
    (( DRX < 0 )) && DRX=0
    (( DTX < 0 )) && DTX=0
    RX_RATE=$(( DRX * 1000000000 / DT_NS ))
    TX_RATE=$(( DTX * 1000000000 / DT_NS ))
  fi
fi
{
  echo "LAST_RX=$RX"
  echo "LAST_TX=$TX"
  echo "LAST_NS=$NOW"
  echo "LAST_IFACE=$IFACE_HASH"
} > "$STATE"

bar() {
  local b=$1
  if   (( b <  1000     )); then printf '▁'
  elif (( b <  10000    )); then printf '▂'
  elif (( b <  50000    )); then printf '▃'
  elif (( b <  250000   )); then printf '▄'
  elif (( b <  1000000  )); then printf '▅'
  elif (( b <  5000000  )); then printf '▆'
  elif (( b <  25000000 )); then printf '▇'
  else                           printf '█'
  fi
}

human() {
  awk -v n="$1" 'BEGIN{
    if      (n < 1024)    printf "%d B/s",   n;
    else if (n < 1048576) printf "%.1f KB/s", n/1024;
    else if (n < 1073741824) printf "%.1f MB/s", n/1048576;
    else                  printf "%.2f GB/s", n/1073741824;
  }'
}

# Pick interface icon: wifi if iface starts with wl, else ethernet
if [[ "$IFACE" =~ ^wl ]]; then
  IFACE_ICON=$''   # wifi
else
  IFACE_ICON=$''   # ethernet
fi

IPADDR=$(ip -4 -o addr show "$IFACE" 2>/dev/null | awk '{print $4; exit}')

BAR_DOWN=$(bar "$RX_RATE")
BAR_UP=$(bar "$TX_RATE")
TEXT="${IFACE_ICON} ↓${BAR_DOWN} ↑${BAR_UP}"
TOOLTIP="${IFACE} (${IPADDR})\n↓ $(human "$RX_RATE")\n↑ $(human "$TX_RATE")"

printf '{"text":"%s","tooltip":"%s","class":"connected"}\n' "$TEXT" "$TOOLTIP"
NETBARS
    chmod +x ~/.local/bin/waybar-net-bars
else
    c_skip "waybar-net-bars"
fi

#-----------------------------------------------------------
# 4) Hyprland config (~/.config/hypr/hyprland.conf)
#-----------------------------------------------------------
HYPR=~/.config/hypr/hyprland.conf
HYPR_MARKER="# Hyprland config — Omarchy-style keybindings on CachyOS (setup.sh)"

if [[ -f $HYPR ]] && grep -qF "$HYPR_MARKER" "$HYPR"; then
    c_skip "Hyprland config"
else
    c_log "Escrevendo $HYPR..."
    mkdir -p ~/.config/hypr
    cat > "$HYPR" <<'HYPRCONF'
# Hyprland config — Omarchy-style keybindings on CachyOS (setup.sh)

############
# Monitor — __MONITOR_NAME__ __MONITOR_RES__ @ __MONITOR_HZ__Hz
############
monitor = __MONITOR_NAME__, __MONITOR_RES__@__MONITOR_HZ__, __MONITOR_POS__, __MONITOR_SCALE__
monitor = , preferred, auto, 1

############
# Variables
############
$mainMod      = SUPER
$terminal     = __TERMINAL__
$fileManager  = __FILE_MANAGER__
$browser      = __BROWSER__
$menu         = __MENU__

############
# Input — teclado ABNT2 (Brasil)
############
input {
    kb_layout  = br
    kb_variant = abnt2
    kb_model   = abnt2
    kb_options = compose:caps
    follow_mouse = 1
    sensitivity = 0
    touchpad {
        natural_scroll = false
    }
}

misc {
    key_press_enables_dpms = true
    mouse_move_enables_dpms = true
    vrr = 2
}

############
# Environment — tema dark Qt/GTK
############
env = QT_QPA_PLATFORMTHEME,kde
env = GTK_THEME,catppuccin-mocha-mauve-standard+default
env = XCURSOR_THEME,Adwaita
env = XCURSOR_SIZE,24

############
# Autostart
############
exec-once = /usr/lib/polkit-kde-authentication-agent-1
exec-once = awww-daemon
exec-once = mako
exec-once = waybar
exec-once = sh -c 'sleep 0.5 && ~/.local/bin/theme-next'

############
# Apps (Omarchy-style)
############
bind = $mainMod, Return,            exec, $terminal
bind = $mainMod SHIFT, Return,      exec, $browser
bind = $mainMod SHIFT, F,           exec, $fileManager
bind = $mainMod SHIFT, B,           exec, $browser
bind = $mainMod, SPACE,             exec, $menu

############
# Janelas
############
bind = $mainMod, W,                 killactive
bind = CTRL ALT, DELETE,            exec, hyprctl kill
bind = $mainMod, J,                 layoutmsg, togglesplit
bind = $mainMod, P,                 pseudo
bind = $mainMod, T,                 togglefloating
bind = $mainMod, F,                 fullscreen, 0
bind = $mainMod CTRL, F,            fullscreenstate, 0 2
bind = $mainMod ALT, F,             fullscreen, 1

############
# Foco
############
bind = $mainMod, left,              movefocus, l
bind = $mainMod, right,             movefocus, r
bind = $mainMod, up,                movefocus, u
bind = $mainMod, down,              movefocus, d

############
# Workspaces 1..10  (code:10..19 = teclas 1..0, layout-independente)
############
bind = $mainMod, code:10, workspace, 1
bind = $mainMod, code:11, workspace, 2
bind = $mainMod, code:12, workspace, 3
bind = $mainMod, code:13, workspace, 4
bind = $mainMod, code:14, workspace, 5
bind = $mainMod, code:15, workspace, 6
bind = $mainMod, code:16, workspace, 7
bind = $mainMod, code:17, workspace, 8
bind = $mainMod, code:18, workspace, 9
bind = $mainMod, code:19, workspace, 10

bind = $mainMod SHIFT, code:10, movetoworkspace, 1
bind = $mainMod SHIFT, code:11, movetoworkspace, 2
bind = $mainMod SHIFT, code:12, movetoworkspace, 3
bind = $mainMod SHIFT, code:13, movetoworkspace, 4
bind = $mainMod SHIFT, code:14, movetoworkspace, 5
bind = $mainMod SHIFT, code:15, movetoworkspace, 6
bind = $mainMod SHIFT, code:16, movetoworkspace, 7
bind = $mainMod SHIFT, code:17, movetoworkspace, 8
bind = $mainMod SHIFT, code:18, movetoworkspace, 9
bind = $mainMod SHIFT, code:19, movetoworkspace, 10

bind = $mainMod SHIFT ALT, code:10, movetoworkspacesilent, 1
bind = $mainMod SHIFT ALT, code:11, movetoworkspacesilent, 2
bind = $mainMod SHIFT ALT, code:12, movetoworkspacesilent, 3
bind = $mainMod SHIFT ALT, code:13, movetoworkspacesilent, 4
bind = $mainMod SHIFT ALT, code:14, movetoworkspacesilent, 5
bind = $mainMod SHIFT ALT, code:15, movetoworkspacesilent, 6
bind = $mainMod SHIFT ALT, code:16, movetoworkspacesilent, 7
bind = $mainMod SHIFT ALT, code:17, movetoworkspacesilent, 8
bind = $mainMod SHIFT ALT, code:18, movetoworkspacesilent, 9
bind = $mainMod SHIFT ALT, code:19, movetoworkspacesilent, 10

bind = $mainMod, S,                 togglespecialworkspace, scratchpad
bind = $mainMod ALT, S,             movetoworkspacesilent, special:scratchpad

bind = $mainMod, TAB,               workspace, e+1
bind = $mainMod SHIFT, TAB,         workspace, e-1
bind = $mainMod CTRL, TAB,          workspace, previous

############
# Mover/trocar janelas e workspaces entre monitores
############
bind = $mainMod SHIFT, left,        swapwindow, l
bind = $mainMod SHIFT, right,       swapwindow, r
bind = $mainMod SHIFT, up,          swapwindow, u
bind = $mainMod SHIFT, down,        swapwindow, d

bind = $mainMod SHIFT ALT, left,    movecurrentworkspacetomonitor, l
bind = $mainMod SHIFT ALT, right,   movecurrentworkspacetomonitor, r
bind = $mainMod SHIFT ALT, up,      movecurrentworkspacetomonitor, u
bind = $mainMod SHIFT ALT, down,    movecurrentworkspacetomonitor, d

bind = ALT, TAB,                    cyclenext
bind = ALT SHIFT, TAB,              cyclenext, prev
bind = ALT, TAB,                    bringactivetotop
bind = ALT SHIFT, TAB,              bringactivetotop

bind = CTRL ALT, TAB,               focusmonitor, +1
bind = CTRL ALT SHIFT, TAB,         focusmonitor, -1

############
# Resize  (code:20 = '-', code:21 = '=')
############
binde = $mainMod, code:20,          resizeactive, -100 0
binde = $mainMod, code:21,          resizeactive,  100 0
binde = $mainMod SHIFT, code:20,    resizeactive, 0 -100
binde = $mainMod SHIFT, code:21,    resizeactive, 0  100

binde = $mainMod ALT, code:20,      resizeactive, -25 0
binde = $mainMod ALT, code:21,      resizeactive,  25 0
binde = $mainMod SHIFT ALT, code:20, resizeactive, 0 -25
binde = $mainMod SHIFT ALT, code:21, resizeactive, 0  25

binde = $mainMod CTRL, code:20,      resizeactive, -300 0
binde = $mainMod CTRL, code:21,      resizeactive,  300 0
binde = $mainMod CTRL SHIFT, code:20, resizeactive, 0 -300
binde = $mainMod CTRL SHIFT, code:21, resizeactive, 0  300

############
# Mouse
############
bind  = $mainMod, mouse_down,       workspace, e+1
bind  = $mainMod, mouse_up,         workspace, e-1
bindm = $mainMod, mouse:272,        movewindow
bindm = $mainMod, mouse:273,        resizewindow

############
# Grupos
############
bind = $mainMod, G,                 togglegroup
bind = $mainMod ALT, G,             moveoutofgroup
bind = $mainMod ALT, left,          moveintogroup, l
bind = $mainMod ALT, right,         moveintogroup, r
bind = $mainMod ALT, up,            moveintogroup, u
bind = $mainMod ALT, down,          moveintogroup, d
bind = $mainMod ALT, TAB,           changegroupactive, f
bind = $mainMod ALT SHIFT, TAB,     changegroupactive, b
bind = $mainMod CTRL, left,         changegroupactive, b
bind = $mainMod CTRL, right,        changegroupactive, f

############
# Copiar/colar universal (estilo Omarchy)
############
bind = $mainMod, C, sendshortcut, CTRL,  Insert, activewindow
bind = $mainMod, V, sendshortcut, SHIFT, Insert, activewindow
bind = $mainMod, X, sendshortcut, CTRL,  X,      activewindow

############
# Mídia / brilho / volume
############
bindel = ,XF86AudioRaiseVolume,  exec, wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%+
bindel = ,XF86AudioLowerVolume,  exec, wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-
bindl  = ,XF86AudioMute,         exec, wpctl set-mute   @DEFAULT_AUDIO_SINK@ toggle
bindl  = ,XF86AudioMicMute,      exec, wpctl set-mute   @DEFAULT_AUDIO_SOURCE@ toggle
bindel = ,XF86MonBrightnessUp,   exec, brightnessctl set +5%
bindel = ,XF86MonBrightnessDown, exec, brightnessctl set 5%-
bindl  = ,XF86AudioNext,         exec, playerctl next
bindl  = ,XF86AudioPause,        exec, playerctl play-pause
bindl  = ,XF86AudioPlay,         exec, playerctl play-pause
bindl  = ,XF86AudioPrev,         exec, playerctl previous

############
# Screenshot
############
bind = ,        PRINT, exec, grim -g "$(slurp)" - | wl-copy
bind = SHIFT,   PRINT, exec, grim - | wl-copy
bind = $mainMod, PRINT, exec, hyprpicker -a

############
# Tema (pywal)
############
bind = $mainMod CTRL, SPACE, exec, ~/.local/bin/theme-next
bind = $mainMod SHIFT, SPACE, exec, pkill -SIGUSR1 waybar

############
# Sair / Power menu
############
bind = $mainMod CTRL, Q, exit
bind = $mainMod, ESCAPE, exec, ~/.local/bin/power-menu
HYPRCONF

    # Substitui placeholders
    sed -i \
        -e "s|__MONITOR_NAME__|${MONITOR_NAME}|g" \
        -e "s|__MONITOR_RES__|${MONITOR_RES}|g" \
        -e "s|__MONITOR_HZ__|${MONITOR_HZ}|g" \
        -e "s|__MONITOR_POS__|${MONITOR_POS}|g" \
        -e "s|__MONITOR_SCALE__|${MONITOR_SCALE}|g" \
        -e "s|__TERMINAL__|${TERMINAL}|g" \
        -e "s|__FILE_MANAGER__|${FILE_MANAGER}|g" \
        -e "s|__BROWSER__|${BROWSER}|g" \
        -e "s|__MENU__|${MENU}|g" \
        "$HYPR"
fi

#-----------------------------------------------------------
# 5) Waybar config.jsonc
#-----------------------------------------------------------
WBAR_CONF=~/.config/waybar/config.jsonc

if [[ -f $WBAR_CONF ]] && grep -q '"custom/power"' "$WBAR_CONF"; then
    c_skip "Waybar config"
else
    c_log "Escrevendo $WBAR_CONF..."
    mkdir -p ~/.config/waybar
    cat > "$WBAR_CONF" <<'WBARCONF'
{
  "layer": "top",
  "position": "top",
  "height": 32,
  "spacing": 6,
  "margin-top": 6,
  "margin-left": 10,
  "margin-right": 10,
  "modules-left": [
    "hyprland/workspaces",
    "hyprland/window"
  ],
  "modules-center": [
    "clock"
  ],
  "modules-right": [
    "tray",
    "pulseaudio",
    "custom/net",
    "cpu",
    "memory",
    "battery",
    "custom/power"
  ],
  "hyprland/workspaces": {
    "format": "{icon}",
    "format-icons": {
      "default": "",
      "active": "",
      "urgent": ""
    },
    "on-click": "activate"
  },
  "hyprland/window": {
    "format": "{title}",
    "max-length": 60,
    "separate-outputs": true
  },
  "clock": {
    "format": "  {:%a %d %b  %H:%M}",
    "tooltip-format": "<big>{:%Y %B}</big>\n<tt><small>{calendar}</small></tt>"
  },
  "cpu": {
    "format": "  {usage}%",
    "interval": 5
  },
  "memory": {
    "format": "  {percentage}%",
    "interval": 5
  },
  "battery": {
    "states": {
      "warning": 30,
      "critical": 15
    },
    "format": "{icon}  {capacity}%",
    "format-charging": "  {capacity}%",
    "format-plugged": "  {capacity}%",
    "format-icons": [
      "",
      "",
      "",
      "",
      ""
    ]
  },
  "custom/net": {
    "exec": "~/.local/bin/waybar-net-bars",
    "return-type": "json",
    "interval": 2,
    "tooltip": true
  },
  "pulseaudio": {
    "format": "{icon}  {volume}%",
    "format-muted": "",
    "format-icons": {
      "default": [
        "",
        "",
        ""
      ]
    },
    "on-click": "wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle",
    "on-click-right": "pavucontrol"
  },
  "tray": {
    "spacing": 8
  },
  "custom/power": {
    "format": "⏻",
    "tooltip": false,
    "on-click": "~/.local/bin/power-menu"
  }
}
WBARCONF
fi

#-----------------------------------------------------------
# 6) Waybar style.css
#-----------------------------------------------------------
WBAR_CSS=~/.config/waybar/style.css

if [[ -f $WBAR_CSS ]] && grep -q "custom-power" "$WBAR_CSS"; then
    c_skip "Waybar style.css"
else
    c_log "Escrevendo $WBAR_CSS..."
    mkdir -p ~/.config/waybar
    cat > "$WBAR_CSS" <<'WBARCSS'
@import url("file:///home/__USER__/.cache/wal/colors-waybar.css");

* {
    font-family: "JetBrainsMono Nerd Font", "Font Awesome 6 Free", "JetBrains Mono", monospace;
    font-size: 13px;
    border: none;
    border-radius: 0;
    min-height: 0;
}

window#waybar {
    background: alpha(@background, 0.85);
    color: @foreground;
    border-radius: 10px;
    border: 1px solid alpha(@color8, 0.5);
}

#workspaces {
    margin-left: 8px;
}

#workspaces button {
    padding: 0 8px;
    margin: 4px 2px;
    color: @color8;
    background: transparent;
    border-radius: 6px;
}

#workspaces button.active {
    color: @background;
    background: @color4;
}

#workspaces button.urgent {
    color: @background;
    background: @color1;
}

#workspaces button:hover {
    background: alpha(@color4, 0.3);
    color: @foreground;
}

#window {
    margin: 0 8px;
    color: @color7;
}

#clock,
#cpu,
#memory,
#battery,
#network,
#custom-net,
#pulseaudio,
#tray,
#custom-power {
    padding: 0 10px;
    margin: 4px 2px;
    color: @foreground;
    background: alpha(@color8, 0.25);
    border-radius: 6px;
}

#custom-power {
    color: @color1;
    font-size: 15px;
    padding: 0 12px;
    margin-right: 8px;
}

#custom-power:hover {
    background: @color1;
    color: @background;
}

#clock {
    color: @color6;
    font-weight: bold;
}

#battery.charging   { color: @color2; }
#battery.warning    { color: @color3; }
#battery.critical:not(.charging) { color: @color1; }

#pulseaudio.muted   { color: @color1; }
#network.disconnected { color: @color1; }
#custom-net.disconnected { color: @color1; }
WBARCSS

    # Substitui usuário no @import do pywal
    sed -i "s|__USER__|${USER}|g" "$WBAR_CSS"
fi

#-----------------------------------------------------------
# 7) Reload
#-----------------------------------------------------------
c_log "Recarregando Hyprland e waybar..."
hyprctl reload 2>/dev/null || c_warn "Hyprland não está rodando (talvez via tty — vai pegar na próxima sessão)"
if pgrep -x waybar > /dev/null; then
    killall waybar 2>/dev/null || true
    sleep 0.3
    setsid waybar > /dev/null 2>&1 &
    disown
fi

#-----------------------------------------------------------
# Pronto
#-----------------------------------------------------------
cat <<EOF

✓ Setup concluído. Backup em: $BACKUP

ATALHOS PRINCIPAIS (Omarchy-style):
  SUPER + Return       → terminal (${TERMINAL})
  SUPER + SPACE        → launcher (${MENU})
  SUPER + SHIFT + F    → file manager (${FILE_MANAGER})
  SUPER + SHIFT + B    → browser
  SUPER + W            → fecha janela
  SUPER + F            → fullscreen
  SUPER + T            → toggle floating
  SUPER + 1..0         → vai pra workspace 1..10
  SUPER + SHIFT + 1..0 → move janela pra workspace 1..10
  SUPER + TAB          → próxima workspace
  SUPER + setas        → muda foco
  SUPER + SHIFT + setas → move janela
  SUPER + C/V/X        → copy/paste/cut universal
  SUPER + S            → scratchpad toggle
  SUPER + CTRL + SPACE → próximo tema (pywal random)
  SUPER + ESC          → power menu
  PRINT                → screenshot área (clipboard)
  SHIFT + PRINT        → screenshot fullscreen (clipboard)
  SUPER + PRINT        → color picker

PRÓXIMOS PASSOS MANUAIS:

  • Coloque wallpapers em ~/Pictures/Wallpapers/ (jpg/png).
    O theme-next roda no autostart e escolhe um aleatório.

  • Steam launch options (por jogo, no Steam UI):
      PROTON_LOG=1 VKD3D_CONFIG=dxr,dxr11 gamemoderun mangohud %command%

  • GE-Proton (necessário pra RT em vários jogos): abra protonup-qt e instale.

  • Pacotes AUR não cobertos pelo script (instale com paru/yay):
      - brave-origin-nightly (ou troque o BROWSER no topo do script)

EOF
