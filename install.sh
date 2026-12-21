#!/usr/bin/env bash
# Instala lo necesario para trabajar en ClinicSay y deja el workspace listo. En la Terminal:
#   curl -fsSL https://raw.githubusercontent.com/clinicsay/install/main/install.sh | bash
# macOS: con Homebrew (lo instala si falta) Git, GitHub CLI, Node.js 22, Docker Desktop (que arranca sin abrir su ventana) y
# Chrome si no hay Chrome ni Edge. Linux (Ubuntu o Debian): lo mismo con apt, y Docker Engine, sin ventana. Después Claude Code,
# el inicio de sesión de GitHub, el workspace en ~/dev/clinicsay-workspace y su setup.mjs, que instala los proyectos. Nada se
# pregunta salvo la contraseña del sistema y el inicio de sesión de GitHub; los accesos de trabajo los pide cada herramienta al
# usarse. Se puede repetir: lo que ya está no se toca y sigue donde se quedó. Opciones, delante de bash:
#   CS_DIR=/otra/carpeta    dónde va el workspace
#   CS_NO_CODE=1            sin Docker ni repos, para quien no programa
#   CS_REF=rama             otra rama del workspace (para probar un cambio del instalador antes de publicarlo)
# Las pantallas siguen el estilo de clack, como el setup.mjs del workspace (tools/cs/ui.mjs); la salida de cada programa va a un
# registro, que se enseña si algo falla. No lleva claves ni datos de ClinicSay: lo privado se baja después, con tu cuenta de GitHub.
set -Eeuo pipefail

ORG=clinicsay
DIR="${CS_DIR:-$HOME/dev/clinicsay-workspace}"
NO_CODE="${CS_NO_CODE:-0}"
LOG="${TMPDIR:-/tmp}/clinicsay-install-$(date +%Y%m%d-%H%M%S).log"
STARTED_MS="$(date +%s)000" # setup.mjs cuenta el tiempo desde aquí
OS="$(uname -s)"
# Con curl | bash, la entrada de bash es el propio guion: lo que pregunta (sudo, GitHub, setup.mjs) lee de la terminal.
if (exec </dev/tty) 2>/dev/null; then TTY=/dev/tty; else TTY=/dev/null; fi
SUDO=""
if [ "$(id -u)" -ne 0 ]; then SUDO=sudo; fi
ME="$(id -un)"

# Lo que dibuja la terminal (como terminal() de tools/cs/ui.mjs).
LIVE=0; [ -t 1 ] && [ -z "${CI:-}" ] && LIVE=1
COLOR=0; [ "$LIVE" = 1 ] && [ -z "${NO_COLOR+x}" ] && [ "${TERM:-}" != dumb ] && COLOR=1
UNICODE=0; case "${LC_ALL:-${LC_CTYPE:-${LANG:-}}}" in *[Uu][Tt][Ff]-8* | *[Uu][Tt][Ff]8*) UNICODE=1 ;; esac
[ "$OS" = Darwin ] && UNICODE=1
sgr() { if [ "$COLOR" = 1 ]; then printf '\033[%sm%s\033[0m' "$1" "$2"; else printf '%s' "$2"; fi; }
# «ClinicSay» en el azul de la marca y «workspace» en gris plomo (zinc-600), pegados, con letra blanca.
case "${COLORTERM:-}:${TERM_PROGRAM:-}" in *truecolor* | *24bit* | *iTerm* | *vscode* | *WezTerm*) BRAND='38;2;14;165;233'; TAG='1;38;2;255;255;255;48;2;14;165;233'; TAG2='1;38;2;255;255;255;48;2;82;82;91' ;;
  *) BRAND='38;5;39'; TAG='1;97;48;5;39'; TAG2='1;97;48;5;240' ;; esac
if [ "$UNICODE" = 1 ]; then
  S_BAR='│' S_TOP='┌' S_END='└' S_DONE='◇' S_STEP='◆' S_WARN='▲' S_STOP='■' S_INFO='●' SPIN=('◒' '◐' '◓' '◑')
else
  S_BAR='|' S_TOP='+' S_END='+' S_DONE='o' S_STEP='*' S_WARN='!' S_STOP='x' S_INFO='*' SPIN=('|' '/' '-' '\')
fi
FIRST=1
FROM=0

p() { printf '%s\n' "$*"; }
bar() { p "$(sgr 2 "$S_BAR")"; }
# Los textos, cortos (heurística 8 de Nielsen, «diseño estético y minimalista»; clig.dev, «di solo lo justo»): cada línea, un
# nombre y, en gris a su lado, un dato (versión, cuenta, tiempo). Solo un aviso o un fallo dicen qué hacer, debajo.
line() { if [ -n "${3:-}" ]; then p "$1  $2  $(sgr 2 "$3")"; else p "$1  $2"; fi; }
below() { p "$1  $2"; if [ -n "${3:-}" ]; then while IFS= read -r l; do p "$(sgr 2 "$S_BAR")  $(sgr 2 "$l")"; done <<<"$3"; fi; }
done_() { line "$(sgr 32 "$S_DONE")" "$1" "${2:-}"; }
info() { line "$(sgr 36 "$S_INFO")" "$1" "${2:-}"; }
warn() { below "$(sgr 33 "$S_WARN")" "$1" "${2:-}"; }
section() { [ "$FIRST" = 1 ] || bar; FIRST=0; p "$(sgr 36 "$S_STEP")  $(sgr 1 "$1")"; }
took() { local s=$((SECONDS - $1)); if [ $s -lt 60 ]; then printf '%s s' $s; else printf '%s min %s s' $((s / 60)) $((s % 60)); fi; }
has() { command -v "$1" >/dev/null 2>&1; }
node_major() { if has node; then node --version | sed -E 's/^v([0-9]+).*/\1/'; else echo 0; fi; }

# Se para: el motivo, cómo seguir, el final de la salida del último programa y dónde está el registro.
fail() {
  trap - ERR
  [ "$LIVE" = 1 ] && printf '\r\033[K\033[?25h'
  below "$(sgr 31 "$S_STOP")" "$(sgr 31 "$1")" "${2:-}"
  if [ -s "$LOG" ]; then
    local tail
    tail="$(tail -c +$((FROM + 1)) "$LOG" | grep -v -E '^(=== |\$ )' | grep -v -E '^[[:space:]]*$' | tail -8 || true)"
    if [ -n "$tail" ]; then bar; while IFS= read -r l; do p "$(sgr 2 "$S_BAR")  $(sgr 2 "${l:0:160}")"; done <<<"$tail"; fi
    p "$(sgr 2 "$S_BAR")  $(sgr 2 "Registro completo: $LOG")"
  fi
  p "$(sgr 2 "$S_END")  Detenido. Corrígelo y vuelve a pegar la línea: sigue donde se quedó."
  p ""
  exit 1
}

# Un programa con un indicador de progreso; su salida va al registro. task "Haciendo" "Hecho" "dato" "cómo arreglarlo" -- orden…
task() {
  local doing=$1 finished=$2 value=$3 fix=$4
  shift 5
  FROM=$(wc -c <"$LOG" 2>/dev/null || echo 0)
  printf '\n=== %s %s\n$ %s\n' "$(date '+%Y-%m-%dT%H:%M:%S')" "$doing" "$*" >>"$LOG"
  local t0=$SECONDS i=0 code=0
  # En un subshell sin la trampa ERR: el fallo lo cuenta task, no el proceso de fondo.
  (trap - ERR; "$@") >>"$LOG" 2>&1 </dev/null &
  local pid=$!
  if [ "$LIVE" = 1 ]; then
    printf '\033[?25l'
    while kill -0 "$pid" 2>/dev/null; do
      printf '\r\033[K%s  %s %s' "$(sgr 36 "${SPIN[i % 4]}")" "$doing" "$(sgr 2 "$(took $t0)")"
      i=$((i + 1)); sleep 0.12
    done
    printf '\r\033[K\033[?25h'
  else p "$S_BAR  $doing..."; fi
  wait "$pid" || code=$?
  printf '=== código %s, %s\n' "$code" "$(took $t0)" >>"$LOG"
  [ "$code" = 0 ] || fail "$doing" "$fix"
  [ -n "$finished" ] || return 0 # un paso de preparación: no deja línea
  if [ $((SECONDS - t0)) -gt 20 ]; then value="${value:+$value · }$(took $t0)"; fi
  done_ "$finished" "$value"
}

LOGO=(
  '     ▄▄███████▄▄▖   '
  '  ▗▟██████████████▄ '
  ' ▟███▛▀       ▝▀███▌'
  '▐███▘  ▗██▀▜█▌   ▘  '
  '████   ▝██▄▄▄       '
  '████     ▝▀▀██      '
  '▝███▙  ▝▜████▀  ▄▄▄ '
  ' ▝████▄▄▖    ▄▄████▀'
  '  ▗██████████████▀  '
  '  ▟▛▀▀▀▀▀▀▀▀▀▀▀     '
)
intro() {
  local where badge about
  if [ "$OS" = Darwin ]; then where="macOS $(sw_vers -productVersion 2>/dev/null)"; else where="$( (. /etc/os-release 2>/dev/null && echo "$PRETTY_NAME") || echo Linux)"; fi
  about="$where · $DIR"
  badge="$(sgr "$TAG" ' ClinicSay ')$(sgr "$TAG2" ' workspace ')"
  p ""
  if [ "$LIVE" = 1 ] && [ "$UNICODE" = 1 ]; then
    local right=("" "" "" "$badge" "" "$(sgr 2 "$about")") i
    for i in "${!LOGO[@]}"; do p "  $(sgr "$BRAND" "${LOGO[$i]}")    ${right[$i]:-}"; done
    p ""
    p "$(sgr 2 "$S_TOP")"
  else
    if [ "$COLOR" = 1 ]; then p "$(sgr 2 "$S_TOP")  $badge"; else p "$S_TOP  ClinicSay workspace"; fi
    p "$(sgr 2 "$S_BAR")  $(sgr 2 "$about")"
  fi
}

# La contraseña del sistema una sola vez, antes de los indicadores (que no pueden preguntar), y viva mientras dure la instalación.
need_sudo() {
  [ -z "$SUDO" ] && return 0
  sudo -n true 2>/dev/null || {
    info 'Contraseña del sistema' 'una vez, para instalar los programas'
    sudo -v <"$TTY" || fail 'Sin contraseña del sistema' 'Vuelve a pegar la línea y escríbela cuando la pida.'
  }
  (while kill -0 $$ 2>/dev/null; do sudo -n true 2>/dev/null; sleep 50; done) &
}

# Docker Desktop (macOS): sin su bienvenida ni su ventana al arrancar y sin arrancar con el sistema; se enciende cuando hace falta.
docker_quiet() {
  local store="$HOME/Library/Group Containers/group.com.docker/settings-store.json"
  mkdir -p "$(dirname "$store")"
  node -e '
    const fs = require("fs"); const f = process.argv[1];
    let s = {}; try { s = JSON.parse(fs.readFileSync(f, "utf8")); } catch {}
    Object.assign(s, { DisplayedOnboarding: true, OpenUIOnStartupDisabled: true });
    if (!("AutoStart" in s)) s.AutoStart = false;
    fs.writeFileSync(f, JSON.stringify(s, null, 2));' "$store"
}

mac() {
  if ! has brew && [ ! -x /opt/homebrew/bin/brew ] && [ ! -x /usr/local/bin/brew ]; then
    need_sudo
    task 'Instalando Homebrew' 'Homebrew' '' 'Mira https://brew.sh y vuelve a pegar la línea.' -- \
      env NONINTERACTIVE=1 /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
  fi
  local brew
  brew="$(command -v brew || ls /opt/homebrew/bin/brew /usr/local/bin/brew 2>/dev/null | head -1)"
  eval "$("$brew" shellenv)"
  # Para las terminales que abras después.
  grep -qs 'brew shellenv' "$HOME/.zprofile" || printf '\neval "$(%s shellenv)"\n' "$brew" >>"$HOME/.zprofile"
  has git && done_ Git "$(git --version | awk '{print $3}')" || task 'Instalando Git' 'Git' '' '' -- brew install git
  has gh && done_ 'GitHub CLI' "$(gh --version | awk 'NR==1{print $3}')" || task 'Instalando GitHub CLI' 'GitHub CLI' '' '' -- brew install gh
  # Node 22, el del back en su CI y en producción, directo (sin gestor de versiones); uno más nuevo que ya tengas, también vale.
  if [ "$(node_major)" -ge 22 ]; then done_ Node.js "$(node --version | tr -d v)"; else
    task 'Instalando Node.js' 'Node.js' '22' '' -- sh -c 'brew install node@22 && brew link --overwrite --force node@22'
  fi
  if [ "$NO_CODE" != 1 ]; then
    if [ -d /Applications/OrbStack.app ] && has docker; then done_ Docker 'OrbStack'
    elif has docker || [ -d /Applications/Docker.app ]; then done_ 'Docker Desktop'; else
      need_sudo
      task 'Instalando Docker Desktop' 'Docker Desktop' '' '' -- brew install --cask docker-desktop
    fi
    # Sus ajustes, solo con Docker Desktop: macOS no deja crear la carpeta de otra app en Group Containers.
    if [ -d /Applications/Docker.app ]; then docker_quiet; fi
  fi
  if [ -d "/Applications/Google Chrome.app" ]; then done_ Navegador 'Google Chrome'
  elif [ -d "/Applications/Microsoft Edge.app" ]; then done_ Navegador 'Microsoft Edge'
  else task 'Instalando Google Chrome' 'Navegador' 'Google Chrome' '' -- brew install --cask google-chrome; fi
}

linux() {
  if ! has apt-get; then
    has git && has gh && has node || fail 'Solo Ubuntu y Debian' 'Instala git, gh, Node.js 22+, Docker y Chrome, y vuelve a pegar la línea.'
    warn 'Ni Ubuntu ni Debian' 'Sigo con los programas que ya tienes.'
    return 0
  fi
  need_sudo
  task 'Actualizando la lista de paquetes' '' '' '' -- $SUDO apt-get update -qq
  if has git && has curl && has gpg; then done_ Git "$(git --version | awk '{print $3}')"
  else task 'Instalando Git' 'Git' '' '' -- $SUDO env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq git curl ca-certificates gnupg; fi
  if has gh; then done_ 'GitHub CLI' "$(gh --version | awk 'NR==1{print $3}')"; else
    # El repositorio oficial de GitHub CLI (cli.github.com).
    gh_repo() {
      $SUDO mkdir -p -m 755 /etc/apt/keyrings
      curl -fsSL https://cli.github.com/packages/githubcli-archive-keyring.gpg | $SUDO tee /etc/apt/keyrings/githubcli-archive-keyring.gpg >/dev/null
      $SUDO chmod go+r /etc/apt/keyrings/githubcli-archive-keyring.gpg
      echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main" \
        | $SUDO tee /etc/apt/sources.list.d/github-cli.list >/dev/null
      $SUDO apt-get update -qq && $SUDO env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq gh
    }
    task 'Instalando GitHub CLI' 'GitHub CLI' '' '' -- gh_repo
  fi
  if [ "$(node_major)" -ge 22 ]; then done_ Node.js "$(node --version | tr -d v)"; else
    # Node 22 (el del back en su CI y en producción), de NodeSource, el repositorio que enlaza nodejs.org para Debian y Ubuntu.
    node_repo() { curl -fsSL https://deb.nodesource.com/setup_22.x | ${SUDO:+$SUDO -E} bash - && $SUDO env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq nodejs; }
    task 'Instalando Node.js' 'Node.js' '22' '' -- node_repo
  fi
  # Los comandos globales de npm (pnpm, cs) en tu carpeta, sin sudo.
  if [ ! -w "$(npm prefix -g 2>/dev/null)" ]; then npm config set prefix "$HOME/.local" >/dev/null 2>&1; done_ 'Comandos de npm' "$HOME/.local"; fi
  if [ "$NO_CODE" != 1 ]; then
    if has docker; then done_ Docker "$(docker --version | awk '{print $3}' | tr -d ,)"; else
      # Docker Engine, el oficial (get.docker.com), sin ventana; tu usuario en el grupo docker para usarlo sin sudo.
      docker_engine() { curl -fsSL https://get.docker.com | $SUDO sh && if [ -n "$SUDO" ]; then $SUDO usermod -aG docker "$ME"; fi; }
      task 'Instalando Docker Engine' 'Docker Engine' '' '' -- docker_engine
    fi
  fi
  if has google-chrome || has google-chrome-stable; then done_ Navegador 'Google Chrome'
  elif has microsoft-edge; then done_ Navegador 'Microsoft Edge'
  elif [ "$(dpkg --print-architecture)" = amd64 ]; then
    chrome_deb() { local deb; deb="$(mktemp -d)/chrome.deb"; curl -fsSL -o "$deb" https://dl.google.com/linux/direct/google-chrome-stable_current_amd64.deb && $SUDO env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq "$deb"; }
    task 'Instalando Google Chrome' 'Navegador' 'Google Chrome' '' -- chrome_deb
  else warn "Sin Chrome para $(dpkg --print-architecture)" 'Instala Chromium y pon su ruta en CS_BROWSER.'; fi
  if grep -qi microsoft /proc/sys/kernel/osrelease 2>/dev/null; then wsl_keyring; fi
}

# WSL: sin escritorio no hay llavero, y cs secret guarda ahí tus claves. GNOME Keyring, el de Ubuntu; cs secret crea en él el
# llavero «ClinicSay» al guardar la primera y lo abre con su contraseña tras cada reinicio, en una ventana que WSLg muestra en
# Windows si los servicios de tu sesión saben dónde está su pantalla (environment.d: desde el próximo arranque; set-environment
# y dbus-update-activation-environment: desde ya).
wsl_keyring() {
  if has gnome-keyring-daemon; then done_ Llavero 'GNOME Keyring'
  else task 'Instalando el llavero' 'Llavero' 'GNOME Keyring' '' -- $SUDO env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends gnome-keyring; fi
  local conf="$HOME/.config/environment.d/60-wslg.conf"
  [ -f "$conf" ] && return 0
  mkdir -p "$(dirname "$conf")"
  printf '# Las ventanas de Linux en Windows (WSLg) también para los servicios de tu sesión, como la del llavero.\nDISPLAY=:0\nWAYLAND_DISPLAY=wayland-0\n' >"$conf"
  systemctl --user set-environment DISPLAY=:0 WAYLAND_DISPLAY=wayland-0 >/dev/null 2>&1 || true
  dbus-update-activation-environment DISPLAY=:0 WAYLAND_DISPLAY=wayland-0 >/dev/null 2>&1 || true
}

# Docker en marcha. Linux: el servicio, y si tu usuario acaba de entrar en el grupo docker, esta instalación sigue con ese grupo
# (sg) sin cerrar la sesión. macOS: Docker Desktop sin su ventana.
DOCKER_SG=0
docker_up() {
  docker info >/dev/null 2>&1 && { done_ Docker 'en marcha'; return 0; }
  if [ "$OS" = Darwin ]; then
    if [ -d /Applications/OrbStack.app ] && has orb; then
      task 'Arrancando OrbStack' 'Docker' 'en marcha' 'Abre OrbStack desde Aplicaciones y vuelve a pegar la línea.' -- orb start
    else
      task 'Arrancando Docker' 'Docker' 'en marcha' 'Ábrelo desde Aplicaciones y vuelve a pegar la línea.' -- \
        docker desktop start --timeout 240
    fi
    return 0
  fi
  if ! $SUDO docker info >/dev/null 2>&1; then
    task 'Arrancando Docker' '' '' 'Mira: sudo systemctl status docker' -- $SUDO systemctl enable --now docker
  fi
  if docker info >/dev/null 2>&1; then done_ Docker 'en marcha'
  elif getent group docker | grep -qw "$ME"; then
    DOCKER_SG=1
    done_ Docker 'en marcha; sin sudo, tras volver a entrar en la sesión'
  else fail 'Docker no responde' 'sudo usermod -aG docker $USER; cierra la sesión, vuelve a entrar y pega la línea otra vez.'; fi
}

# Sin terminal en su salida, gh no hace preguntas (en inglés): da un código y espera a que se autorice en el navegador. El código
# se enseña aquí, copiado si se puede, y la página se abre sola.
github_login() {
  local out="$LOG.gh" code="" t0=$SECONDS i=0 rc=0
  printf '\n=== %s Inicio de sesión en GitHub\n$ gh auth login --web\n' "$(date '+%Y-%m-%dT%H:%M:%S')" >>"$LOG"
  (trap - ERR; gh auth login --hostname github.com --git-protocol https --web) >"$out" 2>&1 </dev/null &
  local pid=$!
  while kill -0 "$pid" 2>/dev/null; do
    if [ -z "$code" ]; then
      code="$(grep -o -E 'code[: (]+[A-Z0-9]{4}-[A-Z0-9]{4}' "$out" 2>/dev/null | grep -o -E '[A-Z0-9]{4}-[A-Z0-9]{4}' | head -1 || true)"
      if [ -n "$code" ]; then
        { printf %s "$code" | pbcopy || printf %s "$code" | wl-copy || printf %s "$code" | xclip -selection clipboard; } >/dev/null 2>&1 || true
        info "Código $code" 'copiado: pégalo en la página que se abrió y autoriza'
        { open https://github.com/login/device || xdg-open https://github.com/login/device; } >/dev/null 2>&1 \
          || p "$(sgr 2 "$S_BAR")  $(sgr 2 'Ábrela tú: https://github.com/login/device')"
        t0=$SECONDS
      fi
    elif [ "$LIVE" = 1 ]; then
      printf '\r\033[K%s  %s %s' "$(sgr 36 "${SPIN[i % 4]}")" 'Esperando a que autorices en el navegador' "$(sgr 2 "$(took $t0)")"
      i=$((i + 1))
    fi
    sleep 0.15
  done
  [ "$LIVE" = 1 ] && printf '\r\033[K'
  wait "$pid" || rc=$?
  FROM=$(wc -c <"$LOG")
  cat "$out" >>"$LOG"; rm -f "$out"
  [ "$rc" = 0 ] || fail 'Inicio de sesión sin completar' 'Vuelve a pegar la línea.'
}

# El espacio libre, solo la primera vez (al repetir, casi todo ya está): unos 7 GB donde van los programas y Docker con sus
# imágenes, y 4 GB donde va el workspace (los repos con sus dependencias y los navegadores de prueba); sin código, 2 y 1.
# Medido en una instalación completa (05/12/2026). Si falta, se avisa y se sigue: si el disco se llena, se para, y al
# repetir la línea sigue donde se quedó.
space() {
  [ -e "$DIR/.local/cs.json" ] && return 0
  local ws="$DIR" sys=/ need_sys=7 need_ws=4 m_ws m_sys f
  while [ ! -e "$ws" ]; do ws="$(dirname "$ws")"; done
  [ "$OS" = Linux ] && sys=/var/lib # apt y Docker
  if [ "$NO_CODE" = 1 ]; then need_sys=2; need_ws=1; fi
  mnt_of() { df -Pk "$1" 2>/dev/null | awk 'NR==2 {print $6}' || true; }
  free_gb() { df -Pk "$1" 2>/dev/null | awk 'NR==2 {printf "%d", $4 / 1048576}' || true; }
  m_ws="$(mnt_of "$ws")"; m_sys="$(mnt_of "$sys")"
  if [ "$m_ws" = "$m_sys" ]; then
    f="$(free_gb "$ws")"
    if [ -n "$f" ] && [ "$f" -lt $((need_sys + need_ws)) ]; then
      warn "Poco espacio en $m_ws: $f GB libres de unos $((need_sys + need_ws))" 'Libera espacio o pon el workspace en otro disco (CS_DIR=/otra/carpeta delante de bash).'
      FIRST=0
    fi
  else
    f="$(free_gb "$sys")"
    if [ -n "$f" ] && [ "$f" -lt "$need_sys" ]; then
      warn "Poco espacio en $m_sys: $f GB libres de unos $need_sys" 'Ahí van siempre los programas y Docker: libera espacio.'
      FIRST=0
    fi
    f="$(free_gb "$ws")"
    if [ -n "$f" ] && [ "$f" -lt "$need_ws" ]; then
      warn "Poco espacio en $m_ws: $f GB libres de unos $need_ws" 'Libera espacio o elige otra carpeta (CS_DIR=/otra/carpeta delante de bash).'
      FIRST=0
    fi
  fi
}

main() {
  : >"$LOG"
  intro
  space
  section 'Programas'
  case "$OS" in
    Darwin) mac ;;
    Linux) linux ;;
    *) fail 'Solo macOS y Linux' 'En Windows, el de PowerShell (README).' ;;
  esac
  export PATH="$HOME/.local/bin:$PATH"
  [ "$NO_CODE" = 1 ] || docker_up
  if has claude; then done_ 'Claude Code' "$(claude --version 2>/dev/null | awk '{print $1}')"; else
    task 'Instalando Claude Code' 'Claude Code' '' 'Mira https://code.claude.com/docs/en/setup y vuelve a pegar la línea.' -- \
      bash -c 'curl -fsSL https://claude.ai/install.sh | bash'
    has claude || fail 'Claude Code no se instaló' 'Mira https://code.claude.com/docs/en/setup y vuelve a pegar la línea.'
  fi
  if [ "${CS_INSTALL_TOOLS_ONLY:-0}" = 1 ]; then bar; p "$(sgr 2 "$S_END")  CS_INSTALL_TOOLS_ONLY: hasta aquí (las pruebas)."; return 0; fi

  section 'GitHub'
  if ! gh auth status >/dev/null 2>&1; then
    github_login
  fi
  gh auth setup-git >/dev/null 2>&1 || true
  done_ Cuenta "$(gh api user --jq .login)"
  gh repo view "$ORG/clinicsay-workspace" --json name >/dev/null 2>&1 \
    || fail "Sin acceso a $ORG/clinicsay-workspace" 'Pide al responsable técnico que te añada al equipo y vuelve a pegar la línea.'

  section 'Workspace'
  if [ -d "$DIR/.git" ]; then
    if [ -n "${CS_REF:-}" ]; then git -C "$DIR" fetch --quiet origin "$CS_REF" && git -C "$DIR" checkout --quiet "$CS_REF" || true; fi
    if git -C "$DIR" pull --ff-only --quiet 2>/dev/null; then done_ clinicsay-workspace 'al día'
    else warn 'clinicsay-workspace sin actualizar' '¿Cambios sin guardar u otra rama? Sigo con lo que hay.'; fi
  else
    mkdir -p "$(dirname "$DIR")"
    task 'Descargando el workspace' clinicsay-workspace "${CS_REF:-}" 'Comprueba tu conexión y vuelve a pegar la línea.' -- \
      gh repo clone "$ORG/clinicsay-workspace" "$DIR" -- --quiet ${CS_REF:+--branch "$CS_REF"}
  fi

  # setup.mjs sigue en esta misma pantalla, con este registro: instala los proyectos y cierra con lo que hay que hacer después.
  cd "$DIR"
  local args=()
  [ "$NO_CODE" = 1 ] && args+=(--no-code)
  trap - ERR
  if [ "$DOCKER_SG" = 1 ]; then
    CS_INSTALLER=1 CS_INSTALL_LOG="$LOG" CS_INSTALL_STARTED="$STARTED_MS" sg docker -c "node setup.mjs ${args[*]:-}" <"$TTY"
  else
    CS_INSTALLER=1 CS_INSTALL_LOG="$LOG" CS_INSTALL_STARTED="$STARTED_MS" node setup.mjs ${args[@]+"${args[@]}"} <"$TTY"
  fi
}

# Todo dentro de main: con curl | bash, nada se ejecuta hasta tener el guion entero. Lo que falla sin avisar, lo dice.
trap 'fail "Error en la línea $LINENO del instalador" ""' ERR
main "$@"
