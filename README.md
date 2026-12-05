# Instalador de ClinicSay

Prepara una computadora para trabajar en ClinicSay con una orden: instala las herramientas, inicia sesión en GitHub y descarga
y configura el [workspace del equipo](https://github.com/clinicsay/clinicsay-workspace), privado de la organización
`clinicsay`. Este repositorio es público porque la orden se ejecuta antes de iniciar sesión, y no lleva credenciales ni datos.

## Uso

**Windows** (PowerShell):

```powershell
irm https://raw.githubusercontent.com/clinicsay/install/main/install.ps1 | iex
```

**macOS y Linux** (Terminal):

```bash
curl -fsSL https://raw.githubusercontent.com/clinicsay/install/main/install.sh | bash
```

Requiere Windows 10 u 11 con winget, macOS, o Ubuntu o Debian; permisos de administrador; una cuenta de GitHub de
`clinicsay`; y unos 11 GB libres (7 en el disco del sistema), que comprueba al empezar.

No hace preguntas: solo pide lo que exige el sistema (un permiso de administrador en Windows, la contraseña en macOS y Linux)
y autorizar GitHub en el navegador. Se puede repetir: omite lo instalado y sigue desde el último paso. Si algo falla, se
detiene con el motivo, cómo corregirlo y la ruta del registro (`clinicsay-install-<fecha>.log`, en la carpeta temporal).

## Qué hace

1. Instala lo que falte, sin tocar lo que ya está:

   | | Windows | macOS | Linux |
   |---|---|---|---|
   | Git, GitHub CLI, Node.js 22 | winget | Homebrew | apt, cli.github.com, NodeSource |
   | Docker | Docker Desktop sobre WSL 2, sin ventana | Docker Desktop, sin ventana | Docker Engine |
   | Navegador | Edge, del sistema | Chrome, si no hay Chrome ni Edge | Chrome, si no hay Chrome ni Edge (amd64) |
   | Claude Code | Instalador oficial | Instalador oficial | Instalador oficial |

2. Inicia sesión en GitHub (`gh auth login`) y configura Git con esa cuenta.
3. Descarga o actualiza el workspace en `C:\dev\clinicsay-workspace` o `~/dev/clinicsay-workspace`.
4. Ejecuta su `setup.mjs`: los proyectos, la base local y el acceso **ClinicSay** (menú Inicio y Windows Terminal; en WSL,
   solo Windows Terminal).

Ajustes del sistema, solo si hacen falta. **Windows:** activa WSL (un reinicio) y la política de PowerShell `RemoteSigned` del
usuario. **macOS:** Homebrew en el `PATH` (`~/.zprofile`). **Linux:** el usuario en el grupo `docker` y, si hace falta, npm
global en `~/.local`. **WSL:** GNOME Keyring para `cs secret`, con su ventana en Windows
(`~/.config/environment.d/60-wslg.conf`); la primera clave crea el llavero «ClinicSay» y pide su contraseña, que vuelve a pedir
tras cada reinicio. Docker Desktop arranca solo cuando el instalador lo necesita (`docker desktop start`), no con el sistema.

## Opciones

Variables de entorno antes de la orden: `$env:CS_NO_CODE = '1'` en Windows; `… | CS_NO_CODE=1 bash` en macOS y Linux.

| Variable | Efecto |
|---|---|
| `CS_DIR` | Carpeta del workspace, también en otro disco (en Windows, fuera de OneDrive) |
| `CS_NO_CODE=1` | Sin Docker, repositorios ni base local, para quien no programa (unos 3 GB) |
| `CS_REF` | Rama del workspace, para probar un cambio de `setup.mjs` antes de publicarlo |
| `CS_INSTALL_TOOLS_ONLY=1` | Para tras las herramientas, antes de GitHub. Lo usa el CI |

## Desinstalación

`cs uninstall`, desde una terminal fuera del workspace, muestra lo que borraría y el trabajo que no está en GitHub; con `--yes`
lo borra (con `--force`, aunque haya trabajo sin subir). Conserva los programas y la sesión de GitHub. Es limpieza, no
seguridad: los accesos se retiran desde las cuentas de cada servicio.

## Seguridad

Solo descarga de fuentes oficiales (winget, Homebrew, apt, cli.github.com, NodeSource, get.docker.com, dl.google.com,
claude.ai), y `main` solo cambia por pull request aprobado y con el CI en verde. Para leer el script antes de ejecutarlo:

**macOS y Linux:**

```bash
curl -fsSLO https://raw.githubusercontent.com/clinicsay/install/main/install.sh && less install.sh && bash install.sh
```

**Windows:**

```powershell
irm https://raw.githubusercontent.com/clinicsay/install/main/install.ps1 -OutFile install.ps1; notepad install.ps1
Get-Content install.ps1 -Raw -Encoding UTF8 | iex
```

## Solución de problemas

| Mensaje | Qué hacer |
|---|---|
| Windows no dio el permiso | Repetir la orden y aceptar en la ventana de permiso |
| Falta winget | Instalar el [Instalador de aplicación](https://apps.microsoft.com/detail/9NBLGGH4NNS1) y repetir |
| Reinicia la computadora | WSL acaba de activarse: reiniciar y repetir |
| Docker no arrancó | `docker desktop start` (o abrir Docker Desktop) y repetir |
| Docker no responde a tu usuario | Linux: cerrar la sesión y volver a entrar, para que se aplique el grupo `docker` |
| Tu cuenta de GitHub no tiene acceso | Pedir al responsable técnico el acceso a `clinicsay` |
| Este instalador sabe de Ubuntu y Debian | En otra distribución, instalar Git, GitHub CLI, Node.js 22, Docker y Chrome |

## Desarrollo

El CI ([`check.yml`](.github/workflows/check.yml)) prueba el instalador en Ubuntu 24.04 limpio (con ShellCheck), macOS y Windows
PowerShell 5.1, en cada push, cada pull request y cada lunes, porque winget, Homebrew, apt y Claude Code cambian sin aviso.

## Licencia

Software propietario y confidencial. © 2026 Doctor Marketing Digital, S.L. (ClinicSay). Ver [LICENSE](LICENSE).
