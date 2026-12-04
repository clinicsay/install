# Instalador de ClinicSay

Deja una computadora lista para trabajar en ClinicSay: instala los programas que falten, te pide entrar en GitHub y trae el
workspace del equipo, que es privado (tu cuenta tiene que estar en la organización).

**Windows** (PowerShell):

```powershell
irm https://raw.githubusercontent.com/clinicsay/install/main/install.ps1 | iex
```

**macOS o Linux** (Terminal):

```bash
curl -fsSL https://raw.githubusercontent.com/clinicsay/install/main/install.sh | bash
```

Qué hace y qué pide, paso a paso, está en el README del workspace. Aquí no hay claves ni datos de ClinicSay: solo instala programas
públicos (con winget, Homebrew o apt), Claude Code con su instalador oficial y, con tu cuenta de GitHub, el workspace.

## Licencia

Software propietario y confidencial: © 2026 Doctor Marketing Digital, S.L. (ClinicSay). Todos los derechos reservados. Ver
[LICENSE](LICENSE).
