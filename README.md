# hyprland-cachyos-setup

Script idempotente que aplica customizações comuns ao **Hyprland + Waybar** em **CachyOS**, focado em conveniência de uso (power menu) e gaming (gamemode, mangohud, VRR).

Baseado em troubleshooting real de configuração — cada peça tem motivo concreto, não é cargo-cult.

## O que aplica

| Categoria | O que faz |
|---|---|
| **Pacotes** | `gamemode`, `lib32-gamemode`, `mangohud`, `lib32-mangohud`, `protonup-qt`, `fuzzel`, `perl` |
| **Monitor** | Configura resolução/refresh/posição (variáveis no topo do script, edite antes de rodar) |
| **VRR** | Habilita `vrr = 2` (fullscreen-only) no bloco `misc { }` do Hyprland — engaja só quando jogo entra em fullscreen real, evitando flicker no desktop |
| **Power menu** | Cria `~/.local/bin/power-menu` usando `fuzzel` como picker. Opções: Shutdown / Reboot / Suspend / Logout |
| **Atalho** | `SUPER + ESC` → abre o power menu (estilo Omarchy) |
| **Waybar** | Adiciona módulo `custom/power` (botão ⏻ vermelho no canto direito) + ajusta espaçamentos |

## Como usar

```bash
git clone https://github.com/<seu-usuario>/hyprland-cachyos-setup.git
cd hyprland-cachyos-setup
```

**Antes de rodar**, edite as variáveis do monitor no topo de `setup.sh`:

```bash
MONITOR_NAME="HDMI-A-1"        # nome reportado por `hyprctl monitors`
MONITOR_RES="1920x1080"        # resolução nativa
MONITOR_HZ="119.88"            # refresh rate — confira os modos disponíveis
MONITOR_POS="0x0"
MONITOR_SCALE="1"
```

Pra descobrir o nome e os modos suportados do seu monitor:

```bash
hyprctl monitors
```

Depois:

```bash
bash setup.sh
```

O script:

- Faz **backup** de tudo que vai modificar em `~/.config-backup-<timestamp>/` antes de mexer
- É **idempotente** — pode rodar várias vezes sem efeito colateral (cada bloco tem `grep -q` antes de aplicar)
- **Não toca em coisas que você customizou** (só adiciona/insere — nunca substitui o arquivo inteiro)

## Atalhos pós-instalação

| Atalho | Ação |
|---|---|
| `SUPER + ESC` | Abre power menu |
| Clique no ⏻ da waybar | Mesmo menu |

## Próximos passos manuais

Coisas que **não dá pra automatizar via script** mas que você provavelmente quer:

**Steam launch options** (por jogo, configure no Steam UI → Properties → Launch Options):

```
PROTON_LOG=1 VKD3D_CONFIG=dxr,dxr11 gamemoderun mangohud %command%
```

**GE-Proton** (necessário pra raytracing em vários jogos modernos):

```
protonup-qt
```

Abre a GUI, escolhe a versão mais recente do GE-Proton, instala. Depois no Steam: `<jogo> → Properties → Compatibility → Force the use of a specific Steam Play compatibility tool → GE-Proton X-XX`.

**Jogos Capcom RE Engine com RT bloqueado no Linux** (ex: Pragmata):

Adicione `/WineDetectionEnabled:False` ao fim das launch options. ⚠️ Cuidado: causa freeze em drivers NVIDIA 595.x devido a uma incompatibilidade conhecida do mesa/vkd3d. Teste e remova se travar.

## Reverter

Se algo der errado, os backups têm o estado original:

```bash
ls ~/.config-backup-*/
```

Restaure copiando os arquivos de volta:

```bash
cp -a ~/.config-backup-<timestamp>/* ~/.config/<onde-estava>/
```

## Compatibilidade

- **Testado em**: CachyOS (kernel `linux-cachyos`), Hyprland 0.55+, Waybar com pywal theming
- **Deve funcionar em**: Arch Linux e derivados com Hyprland + Waybar
- **Não testado em**: outros compositores Wayland (KDE, GNOME, Sway)

## Licença

Unlicense (domínio público). Faça o que quiser.
