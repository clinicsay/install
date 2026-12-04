# Instala lo necesario para trabajar en ClinicSay y deja el workspace listo. En PowerShell:
#   irm https://raw.githubusercontent.com/clinicsay/install/main/install.ps1 | iex
# Con winget (el instalador de Windows): Git, GitHub CLI, Node.js 22 y Docker Desktop; después Claude Code, el inicio de sesión
# de GitHub, el workspace en C:\dev\clinicsay-workspace y su setup.mjs, que instala los proyectos. Los accesos no se piden al
# instalar: cada herramienta pide el suyo al usarse.
# Se puede repetir: lo que ya está no se toca y sigue donde se quedó. Antes de la línea, si hace falta:
#   $env:CS_DIR = 'D:\otra\carpeta'   dónde va el workspace (fuera de OneDrive)
#   $env:CS_NO_CODE = '1'             sin Docker ni repos, para quien no programa
# No lleva claves ni datos de ClinicSay: lo privado se baja después, con tu cuenta de GitHub.

function Install-ClinicSay {
  # Continue y no Stop: en Windows PowerShell 5.1, con Stop, un programa que escribe en stderr (git, gh) cortaría todo.
  $ErrorActionPreference = 'Continue'
  $ProgressPreference = 'SilentlyContinue'
  $Org = 'clinicsay'
  $Dir = if ($env:CS_DIR) { $env:CS_DIR } else { 'C:\dev\clinicsay-workspace' }
  $NoCode = $env:CS_NO_CODE -eq '1'

  function Say($m) { Write-Host $m }
  function Ok($m) { Write-Host "  ok     $m" }
  function Has($c) { [bool](Get-Command $c -ErrorAction SilentlyContinue) }
  # Lo que un instalador acaba de añadir al PATH, sin abrir otra terminal (Claude Code va a ~\.local\bin).
  function Update-Path {
    $env:Path = @([Environment]::GetEnvironmentVariable('Path', 'Machine'), [Environment]::GetEnvironmentVariable('Path', 'User'),
      "$HOME\.local\bin") -join ';'
  }
  function Get-Package($id, $name) {
    Say "  ...    $name"
    winget install --id $id --exact --source winget --silent --accept-package-agreements --accept-source-agreements --disable-interactivity | Out-Host
    # -1978335189 (0x8A15002B): no hay nada que actualizar; -1978335135 (0x8A150061): ya estaba instalado.
    if ($LASTEXITCODE -ne 0 -and $LASTEXITCODE -ne -1978335189 -and $LASTEXITCODE -ne -1978335135) { throw "winget no pudo instalar $name (código $LASTEXITCODE)" }
    Update-Path
    Ok $name
  }
  function Get-NodeMajor { if (Has node) { [int]((node --version) -replace '^v(\d+).*', '$1') } else { 0 } }

  Say "ClinicSay: se instala lo necesario y el workspace en $Dir. Si Windows pregunta si permites cambios, acepta.`n"
  if (-not (Has winget)) {
    Say 'Falta winget (el «Instalador de aplicación» de Windows). Instálalo desde https://apps.microsoft.com/detail/9NBLGGH4NNS1 y vuelve a pegar la línea.'
    return
  }

  Say '1. Programas'
  if (Has git) { Ok 'Git' } else { Get-Package 'Git.Git' 'Git' }
  if (Has gh) { Ok 'GitHub CLI' } else { Get-Package 'GitHub.cli' 'GitHub CLI' }
  # Node 22, el del back en su CI y en producción; uno más nuevo que ya tengas, también vale.
  if ((Get-NodeMajor) -ge 22) { Ok "Node.js $(node --version)" } else { Get-Package 'OpenJS.NodeJS.22' 'Node.js 22' }
  # npm y pnpm traen un .ps1 que PowerShell no ejecuta con la política de fábrica: RemoteSigned, solo para tu usuario.
  if (@('Restricted', 'AllSigned', 'Undefined') -contains "$(Get-ExecutionPolicy)") {
    try { Set-ExecutionPolicy -Scope CurrentUser RemoteSigned -Force -ErrorAction Stop; Ok 'PowerShell ejecuta npm y pnpm (RemoteSigned, solo tu usuario)' }
    catch { Say '  AVISO  No pude cambiar la política de PowerShell: si npm o pnpm no arrancan aquí, úsalos desde Git Bash' }
  }
  if (-not $NoCode) {
    if (Has docker) { Ok 'Docker Desktop' }
    else {
      # Docker Desktop corre sobre WSL 2; instalarlo pide permiso y reiniciar una vez.
      wsl.exe --status *> $null
      if ($LASTEXITCODE -ne 0) {
        Say '  ...    WSL, que necesita Docker (Windows pide permiso)'
        Start-Process wsl.exe -ArgumentList '--install', '--no-distribution' -Verb RunAs -Wait
        Say "`nReinicia la computadora y vuelve a pegar la línea: sigue donde se quedó."
        return
      }
      Get-Package 'Docker.DockerDesktop' 'Docker Desktop'
    }
  }
  if (Has claude) { Ok 'Claude Code' }
  else {
    Say '  ...    Claude Code'
    # En otro PowerShell: su instalador no debe poder cerrar esta ventana.
    powershell.exe -NoProfile -ExecutionPolicy Bypass -Command 'irm https://claude.ai/install.ps1 | iex' | Out-Host
    Update-Path
    if (-not (Has claude)) { throw 'Claude Code no quedó instalado' }
    Ok 'Claude Code'
  }
  if (-not $NoCode) {
    docker info *> $null
    if ($LASTEXITCODE -ne 0) {
      $exe = "$env:ProgramFiles\Docker\Docker\Docker Desktop.exe"
      if (Test-Path $exe) { Start-Process $exe }
      Say '  ...    Docker Desktop arrancando: la primera vez acepta sus condiciones en su ventana (hasta 3 minutos)'
      for ($i = 0; $i -lt 90; $i++) { Start-Sleep 2; docker info *> $null; if ($LASTEXITCODE -eq 0) { break } }
      if ($LASTEXITCODE -ne 0) { Say "`nDocker no arrancó. Ábrelo desde el menú Inicio y, cuando diga que está en marcha, vuelve a pegar la línea."; return }
    }
    Ok 'Docker en marcha'
  }
  if ($env:CS_INSTALL_TOOLS_ONLY -eq '1') { Say "`nCS_INSTALL_TOOLS_ONLY: hasta aquí (las pruebas)."; return }

  Say "`n2. Tu cuenta de GitHub"
  gh auth status *> $null
  if ($LASTEXITCODE -ne 0) {
    Say '  Se abre GitHub en el navegador: entra con tu cuenta, escribe el código que sale aquí y autoriza.'
    gh auth login --hostname github.com --git-protocol https --web
    if ($LASTEXITCODE -ne 0) { Say "`nNo se completó el inicio de sesión en GitHub. Vuelve a pegar la línea."; return }
  }
  gh auth setup-git | Out-Null
  Ok "GitHub: $(gh api user --jq .login) (git entra con esta cuenta)"
  gh repo view "$Org/clinicsay-workspace" --json name *> $null
  if ($LASTEXITCODE -ne 0) { Say "`nTu cuenta de GitHub no tiene acceso a $Org/clinicsay-workspace. Pídele al responsable técnico que te añada y vuelve a pegar la línea."; return }

  Say "`n3. El workspace"
  if (Test-Path "$Dir\.git") {
    git -C $Dir pull --ff-only --quiet 2>$null
    if ($LASTEXITCODE -eq 0) { Ok "Al día, en $Dir" } else { Say "  AVISO  No pude traer lo último a $Dir (¿cambios sin guardar u otra rama?): sigo con lo que hay" }
  } else {
    New-Item -ItemType Directory -Force (Split-Path $Dir) -ErrorAction Stop | Out-Null
    gh repo clone "$Org/clinicsay-workspace" $Dir
    if ($LASTEXITCODE -ne 0) { throw "no se pudo traer el workspace a $Dir" }
    Ok "En $Dir"
  }

  Say "`n4. Los proyectos"
  Set-Location $Dir
  $setupArgs = @()
  if ($NoCode) { $setupArgs += '--no-code' }
  node setup.mjs @setupArgs
}

# Con irm | iex, un exit cerraría la ventana: todo va en una función y los errores se cuentan aquí.
try { Install-ClinicSay }
catch {
  Write-Host "`nSe paró: $($_.Exception.Message)" -ForegroundColor Red
  Write-Host 'Corrige lo de arriba y vuelve a pegar la línea: sigue donde se quedó.'
}
