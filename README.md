# Instalador de ClinicSay

Prepara un equipo para trabajar en ClinicSay con una sola orden: instala las herramientas de desarrollo, inicia sesión en
GitHub y descarga y configura el [workspace del equipo](https://github.com/clinicsay/clinicsay-workspace), un repositorio
privado al que solo acceden los miembros de la organización `clinicsay`.

Este repositorio es público porque la orden de instalación se ejecuta antes de iniciar sesión en GitHub. No contiene
credenciales ni datos de ClinicSay: todo lo privado se descarga después, con la cuenta de GitHub de cada persona.

## Uso

**Windows** (PowerShell):

```powershell
irm https://raw.githubusercontent.com/clinicsay/install/main/install.ps1 | iex
```

**macOS y Linux** (Terminal):

```bash
curl -fsSL https://raw.githubusercontent.com/clinicsay/install/main/install.sh | bash
```

La orden se puede repetir en cualquier momento: omite lo que ya está instalado y continúa desde el último paso completado.

No hace preguntas. Solo pide lo que el sistema exige a una persona: en Windows, un único permiso de administrador para todos
los programas; en macOS y Linux, la contraseña del equipo una vez; y en todos, autorizar el inicio de sesión de GitHub en el
navegador. Cada paso muestra un indicador de progreso con su tiempo, y la salida de los programas va a un registro
(`clinicsay-install-<fecha>.log` en la carpeta temporal). Si algo falla, la instalación se detiene y muestra el motivo, cómo
corregirlo, las últimas líneas de ese paso y la ruta del registro.

## Requisitos

- Windows 10 u 11 con winget, macOS, o Ubuntu o Debian.
- Permisos de administrador: el sistema los solicita una sola vez, al instalar los programas.
- Una cuenta de GitHub que pertenezca a la organización `clinicsay`.
- Unos 11 GB libres: 7 en el disco del sistema, donde van siempre los programas y Docker con sus imágenes, y 4 donde va el
  workspace (los repositorios y sus dependencias); con `CS_NO_CODE`, unos 3. En la primera instalación, el instalador lo
  comprueba y avisa si faltan, sin detenerse.

## Qué hace

1. **Instala las herramientas que falten.** Lo que ya está instalado no se modifica.

   | Componente | Windows | macOS | Linux |
   |---|---|---|---|
   | Git y GitHub CLI | winget | Homebrew | apt (GitHub CLI desde cli.github.com) |
   | Node.js 22 | winget | Homebrew | NodeSource |
   | Docker | Docker Desktop sobre WSL 2 (winget), sin ventana | Docker Desktop (Homebrew), sin ventana | Docker Engine (get.docker.com) |
   | Navegador | Microsoft Edge, incluido en el sistema | Google Chrome, si no hay Chrome ni Edge | Google Chrome, si no hay Chrome ni Edge (solo amd64) |
   | Claude Code | Instalador oficial | Instalador oficial | Instalador oficial |

2. **Inicia sesión en GitHub** (`gh auth login`): muestra el código y lo copia, abre la página de GitHub en el navegador y
   espera la autorización. Después configura Git para usar esa cuenta.
3. **Descarga el workspace** en `C:\dev\clinicsay-workspace` (Windows) o `~/dev/clinicsay-workspace` (macOS y Linux). Si ya
   existe, lo actualiza.
4. **Ejecuta `setup.mjs`** del workspace, que instala y configura los proyectos y, en Windows, crea **ClinicSay** en el menú
   Inicio y en Windows Terminal, que abre el workspace con Claude (en WSL, solo el perfil de Windows Terminal). Su detalle está
   en el README del workspace.

Docker Desktop se configura para usarse desde la terminal: sin la pantalla de bienvenida, sin abrir su ventana y sin arrancar
con el sistema. El instalador lo enciende con `docker desktop start` cuando lo necesita; lo mismo se hace después a mano si
Docker no responde.

Además, aplica estos ajustes del sistema cuando hacen falta:

- **Windows:** activa WSL (pide reiniciar una vez) y fija la política de ejecución de PowerShell en `RemoteSigned` para el
  usuario actual, necesaria para npm y pnpm.
- **macOS:** instala Homebrew y lo añade al `PATH` en `~/.zprofile`.
- **Linux:** añade el usuario al grupo `docker` y, si la carpeta global de npm no admite escritura, la cambia a `~/.local`.
- **WSL:** instala GNOME Keyring, el llavero donde `cs secret` guarda tus claves (sin escritorio no hay ninguno), y deja que
  su ventana se abra en Windows (`~/.config/environment.d/60-wslg.conf`). La primera clave que guardes crea el llavero
  «ClinicSay» y te pide su contraseña; tras cada reinicio la vuelve a pedir al usarlo.

## Opciones

Se definen como variables de entorno antes de la orden: en Windows, `$env:CS_NO_CODE = '1'`; en macOS y Linux, delante de
`bash` (`… | CS_NO_CODE=1 bash`).

| Variable | Efecto |
|---|---|
| `CS_DIR` | Carpeta de destino del workspace, también en otro disco (`D:\dev\clinicsay-workspace`). En Windows, fuera de OneDrive. Docker y los programas quedan en el disco del sistema |
| `CS_NO_CODE=1` | Omite Docker, los repositorios y la base de datos local, para perfiles que no programan |
| `CS_REF` | Rama del workspace que se descarga, para probar un cambio de `setup.mjs` antes de publicarlo |
| `CS_INSTALL_TOOLS_ONLY=1` | Se detiene tras instalar las herramientas, antes de GitHub. Lo usa el CI |

## Desinstalación

Desde una terminal fuera del workspace, `cs uninstall` muestra lo que borraría y el trabajo que no está en GitHub;
`cs uninstall --yes` lo borra: la base local y los servicios de Docker, las copias de clínicas, las credenciales del llavero,
el navegador de trabajo con sus sesiones, las conversaciones de Claude abiertas en el workspace y sus ajustes de ClinicSay, el
acceso del menú Inicio, el comando `cs` y la carpeta del workspace. No se detiene ante trabajo sin subir salvo con `--force`.
Los programas (Git, GitHub CLI, Node.js, Docker, Claude Code) y la sesión de GitHub se conservan.

Es una limpieza, no una medida de seguridad: el acceso al código y a los sistemas se retira desde las cuentas de cada servicio.

## Seguridad

- Solo descarga de fuentes oficiales: winget, Homebrew, apt, cli.github.com, NodeSource, get.docker.com, dl.google.com y
  claude.ai.
- Los cambios en `main` entran únicamente por pull request, con el CI en verde y la aprobación del responsable técnico.
- Para revisar el script antes de ejecutarlo:

  ```powershell
  irm https://raw.githubusercontent.com/clinicsay/install/main/install.ps1 -OutFile install.ps1
  notepad install.ps1
  Get-Content install.ps1 -Raw -Encoding UTF8 | iex
  ```

  ```bash
  curl -fsSLO https://raw.githubusercontent.com/clinicsay/install/main/install.sh
  less install.sh
  bash install.sh
  ```

## Solución de problemas

| Mensaje | Qué hacer |
|---|---|
| Windows no dio el permiso | Repetir la orden y aceptar en la ventana de permiso de Windows |
| Falta winget | Instalar el [Instalador de aplicación](https://apps.microsoft.com/detail/9NBLGGH4NNS1) desde Microsoft Store y repetir la orden |
| Reinicia la computadora | WSL acaba de activarse: reiniciar y repetir la orden |
| Docker no arrancó | Ejecutar `docker desktop start` (o abrir Docker Desktop), esperar a que esté en marcha y repetir la orden |
| Docker no responde a tu usuario | Linux: cerrar la sesión del sistema y volver a entrar, para que se aplique el grupo `docker` |
| Tu cuenta de GitHub no tiene acceso | Pedir al responsable técnico el acceso a la organización `clinicsay` |
| Este instalador sabe de Ubuntu y Debian | En otra distribución, instalar Git, GitHub CLI, Node.js 22, Docker y Chrome, y repetir la orden |

## Desarrollo

El CI ([`check.yml`](.github/workflows/check.yml)) ejecuta el instalador en un Ubuntu 24.04 limpio (con ShellCheck), en macOS y
en Windows PowerShell 5.1, con `CS_INSTALL_TOOLS_ONLY` y `CS_NO_CODE`. Corre en cada push, en cada pull request y cada lunes,
porque winget, Homebrew, apt y el instalador de Claude Code cambian sin aviso.

## Licencia

Software propietario y confidencial. © 2026 Doctor Marketing Digital, S.L. (ClinicSay). Todos los derechos reservados. Ver
[LICENSE](LICENSE).
