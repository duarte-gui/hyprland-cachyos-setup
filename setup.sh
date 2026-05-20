#!/usr/bin/env bash
#
# setup.sh — Customizações Hyprland/CachyOS
#
# O QUE FAZ:
#   1. Instala pacotes de gaming (gamemode, mangohud, protonup-qt, fuzzel)
#   2. Cria script power-menu em ~/.local/bin/power-menu
#   3. Configura monitor no Hyprland (resolução, refresh rate, posição)
#   4. Habilita VRR (vrr=2 — fullscreen-only, evita flicker no desktop)
#   5. Adiciona atalho SUPER+ESC pro power-menu (estilo Omarchy)
#   6. Adiciona botão ⏻ na waybar (canto direito) com cor vermelha
#   7. Ajusta espaçamento da waybar (8px em workspaces e power)
#
# IDEMPOTENTE: pode rodar várias vezes sem efeitos colaterais.
# Sempre faz backup antes de modificar arquivos existentes.
#
# REQUISITOS: CachyOS com Hyprland + Waybar + Fuzzel já instalados.

set -euo pipefail

#=========================================
# Edite ANTES de rodar em hardware diferente
#=========================================
MONITOR_NAME="HDMI-A-1"
MONITOR_RES="1920x1080"
MONITOR_HZ="119.88"
MONITOR_POS="0x0"
MONITOR_SCALE="1"
#=========================================

[[ $EUID -eq 0 ]] && { echo "Não rode como root — o script chama sudo quando necessário."; exit 1; }

c_log()  { printf "\033[1;32m==>\033[0m %s\n" "$*"; }
c_skip() { printf "\033[1;33m--\033[0m %s (já aplicado, pulando)\n" "$*"; }
c_warn() { printf "\033[1;31m!!\033[0m %s\n" "$*"; }

#-----------------------------------------------------------
# 1) Pacotes
#-----------------------------------------------------------
c_log "Instalando pacotes de gaming e dependências..."
sudo pacman -S --needed --noconfirm \
    gamemode lib32-gamemode \
    mangohud lib32-mangohud \
    protonup-qt \
    fuzzel \
    perl

#-----------------------------------------------------------
# 2) Backup dos configs existentes
#-----------------------------------------------------------
TS=$(date +%Y%m%d-%H%M%S)
BACKUP="$HOME/.config-backup-$TS"
mkdir -p "$BACKUP"
for f in ~/.config/hypr/hyprland.conf \
         ~/.config/waybar/config.jsonc \
         ~/.config/waybar/style.css; do
    [[ -f $f ]] && cp -a "$f" "$BACKUP/"
done
c_log "Backup salvo em $BACKUP"

#-----------------------------------------------------------
# 3) Power-menu script
#-----------------------------------------------------------
c_log "Criando ~/.local/bin/power-menu..."
mkdir -p ~/.local/bin
cat > ~/.local/bin/power-menu <<'EOF'
#!/usr/bin/env bash
choice=$(printf "⏻  Shutdown\n  Reboot\n  Suspend\n  Logout" \
    | fuzzel --dmenu --prompt "Power: " --lines 4 --width 20)

case "$choice" in
    *Shutdown*) systemctl poweroff ;;
    *Reboot*)   systemctl reboot ;;
    *Suspend*)  systemctl suspend ;;
    *Logout*)   hyprctl dispatch exit ;;
esac
EOF
chmod +x ~/.local/bin/power-menu

#-----------------------------------------------------------
# 4) Hyprland config
#-----------------------------------------------------------
HYPR=~/.config/hypr/hyprland.conf

if [[ ! -f $HYPR ]]; then
    c_warn "$HYPR não existe — Hyprland está instalado?"
    exit 1
fi

# 4a) Monitor
if ! grep -qE "^monitor\s*=\s*${MONITOR_NAME}" "$HYPR"; then
    c_log "Adicionando monitor ${MONITOR_NAME} @ ${MONITOR_RES}@${MONITOR_HZ}Hz..."
    if grep -q "^# Variables$" "$HYPR"; then
        # Insere antes da seção Variables
        sed -i "/^# Variables$/i\\
############\\
# Monitor — ${MONITOR_NAME} ${MONITOR_RES} @ ${MONITOR_HZ}Hz\\
############\\
monitor = ${MONITOR_NAME}, ${MONITOR_RES}@${MONITOR_HZ}, ${MONITOR_POS}, ${MONITOR_SCALE}\\
monitor = , preferred, auto, 1\\
" "$HYPR"
    else
        # Insere no topo
        sed -i "1i\\
############\\
# Monitor — ${MONITOR_NAME} ${MONITOR_RES} @ ${MONITOR_HZ}Hz\\
############\\
monitor = ${MONITOR_NAME}, ${MONITOR_RES}@${MONITOR_HZ}, ${MONITOR_POS}, ${MONITOR_SCALE}\\
monitor = , preferred, auto, 1\\
" "$HYPR"
    fi
else
    c_skip "Monitor ${MONITOR_NAME}"
fi

# 4b) VRR
if ! grep -qE "^\s*vrr\s*=" "$HYPR"; then
    if grep -q "^misc {" "$HYPR"; then
        c_log "Habilitando VRR (vrr=2) no bloco misc..."
        sed -i '/^misc {$/,/^}$/ { /^}$/i\    vrr = 2
        }' "$HYPR"
    else
        c_log "Criando bloco misc com VRR..."
        printf '\nmisc {\n    vrr = 2\n}\n' >> "$HYPR"
    fi
else
    c_skip "VRR"
fi

# 4c) Atalho SUPER+ESC para power-menu
if ! grep -q "power-menu" "$HYPR"; then
    c_log "Adicionando atalho SUPER+ESC -> power-menu..."
    {
        echo ""
        echo "############"
        echo "# Power menu (Omarchy-style)"
        echo "############"
        echo 'bind = $mainMod, ESCAPE, exec, ~/.local/bin/power-menu'
    } >> "$HYPR"
else
    c_skip "Atalho power-menu"
fi

#-----------------------------------------------------------
# 5) Waybar config.jsonc — adiciona módulo custom/power
#-----------------------------------------------------------
WBAR_CONF=~/.config/waybar/config.jsonc

if [[ -f $WBAR_CONF ]]; then
    if ! grep -q '"custom/power"' "$WBAR_CONF"; then
        c_log "Adicionando módulo custom/power na waybar..."

        # 5a) Inserir "custom/power" no final da lista modules-right
        # Captura o array inteiro e insere "custom/power" antes do ]
        perl -i -0pe '
            s|("modules-right"\s*:\s*\[\n(?:[^\]]*?))(\s*\])|$1,\n    "custom/power"\n$2|s
        ' "$WBAR_CONF"

        # 5b) Adicionar a config do módulo antes do } final do JSON
        # Captura o último }de um sub-bloco seguido pelo } top-level
        perl -i -0pe '
            s|(\n  \})\n(\}\s*)$|$1,\n  "custom/power": \{\n    "format": "⏻",\n    "tooltip": false,\n    "on-click": "~/.local/bin/power-menu"\n  \}\n$2|s
        ' "$WBAR_CONF"
    else
        c_skip "Módulo custom/power"
    fi
else
    c_warn "$WBAR_CONF não existe — pulando waybar"
fi

#-----------------------------------------------------------
# 6) Waybar style.css — estilo do botão + espaçamentos
#-----------------------------------------------------------
WBAR_CSS=~/.config/waybar/style.css

if [[ -f $WBAR_CSS ]]; then
    if ! grep -q "custom-power" "$WBAR_CSS"; then
        c_log "Adicionando estilo (custom-power + workspaces margin)..."
        cat >> "$WBAR_CSS" <<'EOF'

/* === Adicionado pelo setup.sh === */
#workspaces {
    margin-left: 8px;
}

#custom-power {
    color: @color1;
    font-size: 15px;
    padding: 0 12px;
    margin: 4px 8px 4px 2px;
    background: alpha(@color8, 0.25);
    border-radius: 6px;
}

#custom-power:hover {
    background: @color1;
    color: @background;
}
EOF
    else
        c_skip "Estilo do botão power"
    fi
fi

#-----------------------------------------------------------
# 7) Reload
#-----------------------------------------------------------
c_log "Recarregando Hyprland e waybar..."
hyprctl reload 2>/dev/null || c_warn "Hyprland não está rodando (talvez via tty)"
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

ATALHOS:
  SUPER + ESC          → power menu (Shutdown / Reboot / Suspend / Logout)
  Clique no botão ⏻   → mesmo menu

PRÓXIMOS PASSOS (não automatizáveis):

  • Steam launch options (configure por jogo no Steam UI):
      PROTON_LOG=1 VKD3D_CONFIG=dxr,dxr11 gamemoderun mangohud %command%

  • Jogos Capcom RE Engine com RT bloqueado no Linux:
      adicione /WineDetectionEnabled:False
      Cuidado: causa freeze no driver NVIDIA 595.x.

  • GE-Proton: abra protonup-qt (GUI) e instale a versão mais recente.
  • Para jogos que querem RT: força GE-Proton em Properties → Compatibility.

EOF
