#!/usr/bin/env bash
# Instala lo necesario para trabajar en ClinicSay y deja el workspace listo. En la Terminal:
#   curl -fsSL https://raw.githubusercontent.com/clinicsay/install/main/install.sh | bash
# macOS: con Homebrew (lo instala si falta) Git, GitHub CLI, Node.js 22, Docker Desktop y Chrome si no hay Chrome ni Edge.
# Linux (Ubuntu o Debian): lo mismo con apt. Después Claude Code, el inicio de sesión de GitHub, el workspace en
# ~/dev/clinicsay-workspace y su setup.mjs, que instala los proyectos. Los accesos no se piden al instalar: cada herramienta
# pide el suyo al usarse. Se puede repetir: lo que ya está no se toca y sigue donde se quedó. Opciones, delante de bash:
#   CS_DIR=/otra/carpeta    dónde va el workspace
#   CS_NO_CODE=1            sin Docker ni repos, para quien no programa
# No lleva claves ni datos de ClinicSay: lo privado se baja después, con tu cuenta de GitHub.
set -Eeuo pipefail

ORG=clinicsay
DIR="${CS_DIR:-$HOME/dev/clinicsay-workspace}"
NO_CODE="${CS_NO_CODE:-0}"

say() { printf '%s\n' "$*"; }
ok() { printf '  ok     %s\n' "$*"; }
has() { command -v "$1" >/dev/null 2>&1; }
node_major() { if has node; then node --version | sed -E 's/^v([0-9]+).*/\1/'; else echo 0; fi; }
# Con curl | bash, la entrada de bash es el propio guion: lo que pregunta (sudo, GitHub, setup.mjs) lee de la terminal.
if (exec </dev/tty) 2>/dev/null; then TTY=/dev/tty; else TTY=/dev/null; fi
SUDO=""
if [ "$(id -u)" -ne 0 ]; then SUDO=sudo; fi

mac() {
  if ! has brew; then
    say "  ...    Homebrew (pide la contraseña de tu Mac)"
    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)" <"$TTY"
  fi
  local brew
  brew="$(command -v brew || ls /opt/homebrew/bin/brew /usr/local/bin/brew 2>/dev/null | head -1)"
  eval "$("$brew" shellenv)"
  # Para las terminales que abras después.
  grep -qs 'brew shellenv' "$HOME/.zprofile" || printf '\neval "$(%s shellenv)"\n' "$brew" >>"$HOME/.zprofile"
  ok Homebrew
  has git && ok Git || { brew install git; ok Git; }
  has gh && ok "GitHub CLI" || { brew install gh; ok "GitHub CLI"; }
  # Node 22, el del back en su CI y en producción; uno más nuevo que ya tengas, también vale.
  [ "$(node_major)" -ge 22 ] && ok "Node.js $(node --version)" || { brew install node@22 && brew link --overwrite --force node@22; ok "Node.js $(node --version)"; }
  if [ "$NO_CODE" != 1 ]; then
    has docker && ok "Docker Desktop" || { brew install --cask docker-desktop; ok "Docker Desktop"; }
  fi
  if [ -d "/Applications/Google Chrome.app" ] || [ -d "/Applications/Microsoft Edge.app" ]; then ok "Chrome o Edge"
  else brew install --cask google-chrome; ok "Google Chrome"; fi
}

linux() {
  if ! has apt-get; then
    say "Este instalador sabe de Ubuntu y Debian. En otra distribución instala tú git, gh, Node.js 22 o más, Docker y Chrome, y vuelve a pegar la línea."
    has git && has gh && has node || return 1
    return 0
  fi
  $SUDO apt-get update -qq
  $SUDO apt-get install -y -qq git curl ca-certificates gnupg >/dev/null
  ok Git
  if has gh; then ok "GitHub CLI"; else
    # El repositorio oficial de GitHub CLI (cli.github.com).
    $SUDO mkdir -p -m 755 /etc/apt/keyrings
    curl -fsSL https://cli.github.com/packages/githubcli-archive-keyring.gpg | $SUDO tee /etc/apt/keyrings/githubcli-archive-keyring.gpg >/dev/null
    $SUDO chmod go+r /etc/apt/keyrings/githubcli-archive-keyring.gpg
    echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main" \
      | $SUDO tee /etc/apt/sources.list.d/github-cli.list >/dev/null
    $SUDO apt-get update -qq && $SUDO apt-get install -y -qq gh >/dev/null
    ok "GitHub CLI"
  fi
  if [ "$(node_major)" -ge 22 ]; then ok "Node.js $(node --version)"; else
    # Node 22 (el del back en su CI y en producción), de NodeSource, el repositorio que enlaza nodejs.org para Debian y Ubuntu.
    curl -fsSL https://deb.nodesource.com/setup_22.x | ${SUDO:+$SUDO -E} bash - >/dev/null
    $SUDO apt-get install -y -qq nodejs >/dev/null
    ok "Node.js $(node --version)"
  fi
  # Los comandos globales de npm (pnpm, cs) en tu carpeta, sin sudo.
  if [ ! -w "$(npm prefix -g)" ]; then npm config set prefix "$HOME/.local"; ok "npm instala lo global en ~/.local"; fi
  if [ "$NO_CODE" != 1 ]; then
    if has docker; then ok Docker; else
      curl -fsSL https://get.docker.com | $SUDO sh >/dev/null
      [ -n "$SUDO" ] && $SUDO usermod -aG docker "$USER"
      ok Docker
    fi
  fi
  if has google-chrome || has microsoft-edge || has google-chrome-stable; then ok "Chrome o Edge"
  elif [ "$(dpkg --print-architecture)" = amd64 ]; then
    local deb
    deb="$(mktemp -d)/chrome.deb"
    curl -fsSL -o "$deb" https://dl.google.com/linux/direct/google-chrome-stable_current_amd64.deb
    $SUDO apt-get install -y -qq "$deb" >/dev/null
    ok "Google Chrome"
  else say "  AVISO  No hay Chrome para $(dpkg --print-architecture): instala Chromium y pon su ruta en CS_BROWSER"; fi
}

main() {
  say "ClinicSay: se instala lo necesario y el workspace en $DIR."
  say ""
  say "1. Programas"
  case "$(uname -s)" in
    Darwin) mac ;;
    Linux) linux ;;
    *) say "Este instalador es para macOS y Linux; en Windows, el de PowerShell (README)."; return 1 ;;
  esac
  export PATH="$HOME/.local/bin:$PATH"
  if has claude; then ok "Claude Code"; else
    curl -fsSL https://claude.ai/install.sh | bash >/dev/null
    has claude || { say "Claude Code no quedó instalado: mira https://code.claude.com/docs/en/setup"; return 1; }
    ok "Claude Code"
  fi
  if [ "$NO_CODE" != 1 ]; then
    if ! docker info >/dev/null 2>&1; then
      [ "$(uname -s)" = Darwin ] && open -a Docker
      say "  ...    Esperando a Docker (la primera vez, acepta sus condiciones en su ventana; hasta 3 minutos)"
      for _ in $(seq 90); do docker info >/dev/null 2>&1 && break; sleep 2; done
      if ! docker info >/dev/null 2>&1; then
        if [ "$(uname -s)" = Linux ]; then say "Docker no responde a tu usuario: cierra la sesión del sistema, vuelve a entrar y pega la línea otra vez."
        else say "Docker no arrancó. Ábrelo desde Aplicaciones y, cuando esté en marcha, vuelve a pegar la línea."; fi
        return 1
      fi
    fi
    ok "Docker en marcha"
  fi
  if [ "${CS_INSTALL_TOOLS_ONLY:-0}" = 1 ]; then say ""; say "CS_INSTALL_TOOLS_ONLY: hasta aquí (las pruebas)."; return 0; fi

  say ""
  say "2. Tu cuenta de GitHub"
  if ! gh auth status >/dev/null 2>&1; then
    say "  Se abre GitHub en el navegador: entra con tu cuenta, escribe el código que sale aquí y autoriza."
    gh auth login --hostname github.com --git-protocol https --web <"$TTY"
  fi
  gh auth setup-git >/dev/null
  ok "GitHub: $(gh api user --jq .login) (git entra con esta cuenta)"
  if ! gh repo view "$ORG/clinicsay-workspace" --json name >/dev/null 2>&1; then
    say ""
    say "Tu cuenta de GitHub no tiene acceso a $ORG/clinicsay-workspace. Pídele al responsable técnico que te añada y vuelve a pegar la línea."
    return 1
  fi

  say ""
  say "3. El workspace"
  if [ -d "$DIR/.git" ]; then
    if git -C "$DIR" pull --ff-only --quiet 2>/dev/null; then ok "Al día, en $DIR"
    else say "  AVISO  No pude traer lo último a $DIR (¿cambios sin guardar u otra rama?): sigo con lo que hay"; fi
  else
    mkdir -p "$(dirname "$DIR")"
    gh repo clone "$ORG/clinicsay-workspace" "$DIR"
    ok "En $DIR"
  fi

  say ""
  say "4. Los proyectos"
  cd "$DIR"
  if [ "$NO_CODE" = 1 ]; then node setup.mjs --no-code <"$TTY"; else node setup.mjs <"$TTY"; fi
}

# Todo dentro de main: con curl | bash, nada se ejecuta hasta tener el guion entero. Lo que falla para todo y lo dice.
trap 'say ""; say "Se paró. Corrige lo de arriba y vuelve a pegar la línea: sigue donde se quedó."' ERR
main "$@"
