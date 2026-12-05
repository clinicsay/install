# Instala lo necesario para trabajar en ClinicSay y deja el workspace listo. En PowerShell:
#   irm https://raw.githubusercontent.com/clinicsay/install/main/install.ps1 | iex
# Con winget (el instalador de Windows): Git, GitHub CLI, Node.js 22 y Docker Desktop (que arranca sin abrir su ventana); después
# Claude Code, el inicio de sesión de GitHub, el workspace en C:\dev\clinicsay-workspace y su setup.mjs, que instala los
# proyectos. Nada se pregunta salvo el permiso de Windows y el inicio de sesión de GitHub; los accesos de trabajo los pide cada
# herramienta al usarse. Se puede repetir: lo que ya está no se toca y sigue donde se quedó. Antes de la línea, si hace falta:
#   $env:CS_DIR = 'D:\otra\carpeta'   dónde va el workspace (fuera de OneDrive)
#   $env:CS_NO_CODE = '1'             sin Docker ni repos, para quien no programa
#   $env:CS_REF = 'rama'              otra rama del workspace (para probar un cambio del instalador antes de publicarlo)
# Las pantallas siguen el estilo de clack, como el setup.mjs del workspace (tools/cs/ui.mjs); la salida de cada programa va a un
# registro, que se enseña si algo falla. No lleva claves ni datos de ClinicSay: lo privado se baja después, con tu cuenta de GitHub.

function Install-ClinicSay {
  # Continue y no Stop: en Windows PowerShell 5.1, con Stop, un programa que escribe en stderr (git, gh) cortaría todo.
  $ErrorActionPreference = 'Continue'
  $ProgressPreference = 'SilentlyContinue'
  try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch { }
  $Host.UI.RawUI.WindowTitle = 'ClinicSay · instalación'
  $Org = 'clinicsay'
  $Dir = if ($env:CS_DIR) { $env:CS_DIR } else { 'C:\dev\clinicsay-workspace' }
  $NoCode = $env:CS_NO_CODE -eq '1'
  $Log = Join-Path $env:TEMP ("clinicsay-install-{0}.log" -f (Get-Date -Format 'yyyyMMdd-HHmmss'))
  $Started = Get-Date
  $Live = -not [Console]::IsOutputRedirected
  $St = @{ First = $true }

  # Los símbolos de clack, por su código: no dependen de cómo se guarde este fichero.
  $S = @{ Bar = [char]0x2502; Top = [char]0x250C; End = [char]0x2514; Done = [char]0x25C7; Step = [char]0x25C6; Warn = [char]0x25B2
    Stop = [char]0x25A0; Info = [char]0x25CF; H = [char]0x2500; TR = [char]0x256E; BR = [char]0x256F; Join = [char]0x251C }
  $Spin = @([char]0x25D2, [char]0x25D0, [char]0x25D3, [char]0x25D1)
  # El logo de ClinicSay (la burbuja con la S), el mismo de tools/cs/ui.mjs, en UTF-8 y base64.
  $Logo = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String('ICAgICDiloTiloTilojilojilojilojilojilojilojiloTiloTilpYgICAKICDilpfilp/ilojilojilojilojilojilojilojilojilojilojilojilojilojilojiloQgCiDilp/ilojilojilojilpviloAgICAgICAg4pad4paA4paI4paI4paI4paMCuKWkOKWiOKWiOKWiOKWmCAg4paX4paI4paI4paA4pac4paI4paMICAg4paYICAK4paI4paI4paI4paIICAg4pad4paI4paI4paE4paE4paEICAgICAgIArilojilojilojiloggICAgIOKWneKWgOKWgOKWiOKWiCAgICAgIArilp3ilojilojilojilpkgIOKWneKWnOKWiOKWiOKWiOKWiOKWgCAg4paE4paE4paEIAog4pad4paI4paI4paI4paI4paE4paE4paWICAgIOKWhOKWhOKWiOKWiOKWiOKWiOKWgAogIOKWl+KWiOKWiOKWiOKWiOKWiOKWiOKWiOKWiOKWiOKWiOKWiOKWiOKWiOKWiOKWgCAgCiAg4paf4pab4paA4paA4paA4paA4paA4paA4paA4paA4paA4paA4paAICAgICA=')) -split "`n"

  function Bar { Write-Host $S.Bar -ForegroundColor DarkGray }
  function Line($Sym, $Color, $Text, $Detail) {
    Write-Host "$Sym  " -ForegroundColor $Color -NoNewline; Write-Host $Text
    if ($Detail) { Write-Host "$($S.Bar)  $Detail" -ForegroundColor DarkGray }
  }
  function Done($Text, $Detail) { Line $S.Done DarkGreen $Text $Detail }
  function Info($Text, $Detail) { Line $S.Info DarkCyan $Text $Detail }
  function Warn($Text, $Detail) { Line $S.Warn DarkYellow $Text $Detail }
  function Section($Text) {
    if (-not $St.First) { Bar }
    $St.First = $false
    Write-Host "$($S.Step)  " -ForegroundColor DarkCyan -NoNewline; Write-Host $Text -ForegroundColor White
  }
  function Took($Since) {
    $s = [int]((Get-Date) - $Since).TotalSeconds
    if ($s -lt 60) { "$s s" } else { '{0} min {1} s' -f [math]::Floor($s / 60), ($s % 60) }
  }
  # Se para: el motivo, cómo seguir, el final de la salida del último programa y dónde está el registro.
  function Fail($Text, $Fix, $Tail) {
    Write-Host "$($S.Stop)  $Text" -ForegroundColor DarkRed
    if ($Fix) { foreach ($l in "$Fix" -split "`n") { Write-Host "$($S.Bar)  " -ForegroundColor DarkGray -NoNewline; Write-Host $l } }
    if ($Tail) {
      Bar
      $max = if ($Live) { [Console]::WindowWidth - 5 } else { 160 }
      foreach ($l in $Tail) { $l = "$l"; if ($l.Length -gt $max) { $l = $l.Substring(0, $max - 1) + [char]0x2026 }; Write-Host "$($S.Bar)  $l" -ForegroundColor DarkGray }
    }
    if (Test-Path $Log) { Write-Host "$($S.Bar)  Registro completo: $Log" -ForegroundColor DarkGray }
    Write-Host "$($S.End)  " -ForegroundColor DarkGray -NoNewline
    Write-Host 'Se paró aquí. Corrígelo y vuelve a pegar la línea de instalación: sigue donde se quedó.'
    Write-Host ''
    throw 'clinicsay-stop'
  }
  # Un programa con un indicador de progreso; su salida va al registro. Ok: los códigos de salida que no son error.
  function Task($Doing, $DoneText, $Exe, $ArgLine, $Detail, $Fix, [int[]]$Ok = @(0)) {
    $out = "$Log.out"; $err = "$Log.err"
    Add-Content -Path $Log -Encoding UTF8 -Value "`n=== $(Get-Date -Format o) $Doing`n$ $Exe $ArgLine"
    $t0 = Get-Date
    $p = Start-Process -FilePath $Exe -ArgumentList $ArgLine -NoNewWindow -PassThru -RedirectStandardOutput $out -RedirectStandardError $err
    $null = $p.Handle # sin esto, PowerShell 5.1 pierde el código de salida
    $i = 0
    if ($Live) { try { [Console]::CursorVisible = $false } catch { } } else { Write-Host "$($S.Bar)  $Doing..." }
    while (-not $p.HasExited) {
      if ($Live) {
        Write-Host "`r$($Spin[$i % 4])  " -ForegroundColor DarkCyan -NoNewline
        Write-Host "$Doing " -NoNewline; Write-Host "$(Took $t0)   " -ForegroundColor DarkGray -NoNewline
        $i++
      }
      Start-Sleep -Milliseconds 120
    }
    $p.WaitForExit()
    if ($Live) { Write-Host ("`r" + (' ' * ([Console]::WindowWidth - 1)) + "`r") -NoNewline; try { [Console]::CursorVisible = $true } catch { } }
    $lines = @(Get-Content $out, $err -ErrorAction SilentlyContinue)
    if ($lines) { Add-Content -Path $Log -Encoding UTF8 -Value $lines }
    Add-Content -Path $Log -Encoding UTF8 -Value "=== código $($p.ExitCode), $(Took $t0)"
    Remove-Item $out, $err -ErrorAction SilentlyContinue
    if ($Ok -notcontains $p.ExitCode) { Fail $Doing $Fix ($lines | Where-Object { "$_".Trim() } | Select-Object -Last 8) }
    $long = ((Get-Date) - $t0).TotalSeconds -gt 20
    Done ($(if ($long) { "$DoneText  ($(Took $t0))" } else { $DoneText })) $Detail
  }
  # Lo que lleva escrito un fichero que otro programa sigue escribiendo.
  function Read-Shared($f) {
    try { $fs = [IO.File]::Open($f, 'Open', 'Read', 'ReadWrite'); $r = New-Object IO.StreamReader $fs; $t = $r.ReadToEnd(); $r.Close(); $t } catch { '' }
  }
  function Has($c) { [bool](Get-Command $c -ErrorAction SilentlyContinue) }
  # Lo que un instalador acaba de añadir al PATH, sin abrir otra terminal (Claude Code va a ~\.local\bin).
  function Update-Path {
    $env:Path = @([Environment]::GetEnvironmentVariable('Path', 'Machine'), [Environment]::GetEnvironmentVariable('Path', 'User'),
      "$HOME\.local\bin") -join ';'
  }
  # Los programas que faltan, con winget y en un solo proceso con permiso de administrador: Windows lo pide una vez, no una por
  # programa (y la ventana de permiso sale delante, no escondida en la barra de tareas). El proceso apunta en $status cuándo
  # empieza y acaba cada uno; aquí se dibuja el avance. Códigos que no son error: -1978335189 (0x8A15002B), nada que actualizar;
  # -1978335135 (0x8A150061), ya estaba instalado.
  function Install-Programs($Pkgs) {
    $status = "$Log.status"
    $script = Join-Path $env:TEMP 'clinicsay-install-programs.ps1'
    Remove-Item $status -ErrorAction SilentlyContinue
    Set-Content -Path $script -Encoding UTF8 -Value @'
param([string]$Ids, [string]$Log, [string]$Status)
foreach ($id in $Ids -split ',') {
  Add-Content -Path $Status -Value "start $id"
  Add-Content -Path $Log -Encoding UTF8 -Value "`n=== $(Get-Date -Format o) winget install $id (con permiso de administrador)"
  $out = & winget install --id $id --exact --source winget --silent --accept-package-agreements --accept-source-agreements --disable-interactivity 2>&1
  $code = $LASTEXITCODE
  Add-Content -Path $Log -Encoding UTF8 -Value ($out | Where-Object { "$_" -match '\w' } | Out-String)
  Add-Content -Path $Log -Encoding UTF8 -Value "=== código $code"
  Add-Content -Path $Status -Value "end $id $code"
}
'@
    $all = @($Pkgs | ForEach-Object { $_[1] })
    $names = if ($all.Count -gt 1) { ($all[0..($all.Count - 2)] -join ', ') + ' y ' + $all[-1] } else { $all[0] }
    Info 'Windows pedirá permiso una sola vez' "para instalar $names; acepta en su ventana"
    Add-Content -Path $Log -Encoding UTF8 -Value "`n=== $(Get-Date -Format o) Instalando $names"
    try {
      $p = Start-Process powershell.exe -Verb RunAs -WindowStyle Hidden -PassThru `
        -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$script`" -Ids $(($Pkgs | ForEach-Object { $_[0] }) -join ',') -Log `"$Log`" -Status `"$status`""
    } catch { Fail 'Windows no dio el permiso' 'Sin él no se pueden instalar los programas. Vuelve a pegar la línea y acepta en la ventana de permiso.' }
    if ($Live) { try { [Console]::CursorVisible = $false } catch { } }
    foreach ($pkg in $Pkgs) {
      $id, $name, $detail = $pkg
      $t0 = Get-Date; $i = 0; $end = $null
      while (-not $end) {
        $end = @(Get-Content $status -ErrorAction SilentlyContinue) | Where-Object { $_ -like "end $id *" } | Select-Object -First 1
        if ($end -or $p.HasExited) { break }
        if ($Live) {
          Write-Host "`r$($Spin[$i % 4])  " -ForegroundColor DarkCyan -NoNewline
          Write-Host "Instalando $name " -NoNewline; Write-Host "$(Took $t0)   " -ForegroundColor DarkGray -NoNewline
          $i++
        }
        Start-Sleep -Milliseconds 120
      }
      if ($Live) { Write-Host ("`r" + (' ' * ([Console]::WindowWidth - 1)) + "`r") -NoNewline }
      if (-not $end) { $end = @(Get-Content $status -ErrorAction SilentlyContinue) | Where-Object { $_ -like "end $id *" } | Select-Object -First 1 }
      $code = if ($end) { [int]($end -split ' ')[2] } else { $null }
      if (@(0, -1978335189, -1978335135) -notcontains $code) {
        if ($Live) { try { [Console]::CursorVisible = $true } catch { } }
        $tail = Get-Content $Log -Tail 40 | Where-Object { "$_".Trim() -and "$_" -notmatch '^(=== |\$ )' } | Select-Object -Last 8
        Fail "Instalando $name" "winget no pudo instalar $name. Prueba a instalarlo a mano y vuelve a pegar la línea." $tail
      }
      $long = ((Get-Date) - $t0).TotalSeconds -gt 20
      Done ($(if ($long) { "$name  ($(Took $t0))" } else { $name })) $detail
    }
    $p.WaitForExit()
    if ($Live) { try { [Console]::CursorVisible = $true } catch { } }
    Remove-Item $script, $status -ErrorAction SilentlyContinue
    Update-Path
  }
  function Get-Version($Cmd, $Arg, $Pattern) { if (Has $Cmd) { $m = [regex]::Match("$(& $Cmd $Arg 2>$null)", $Pattern); if ($m.Success) { $m.Groups[1].Value } } }

  # Portada: el logo y lo que se va a hacer.
  $build = [Environment]::OSVersion.Version.Build
  $where = "Windows $(if ($build -ge 22000) { '11' } else { '10' })"
  Write-Host ''
  $right = @('', '', 'title', '', $where, $Dir)
  # El logo, donde la fuente tiene los cuartos de bloque (Windows Terminal, la de Windows 11, y VS Code), en el azul de la marca;
  # en la consola clásica de Windows 10, solo el título.
  $modern = $env:WT_SESSION -or $env:TERM_PROGRAM
  $title = { Write-Host ' ClinicSay ' -ForegroundColor White -BackgroundColor DarkCyan -NoNewline; Write-Host '  Instalación del entorno de trabajo' }
  if ($modern) {
    for ($i = 0; $i -lt $Logo.Count; $i++) {
      Write-Host ("  $([char]27)[38;2;14;165;233m" + $Logo[$i] + "$([char]27)[0m   ") -NoNewline
      if ($right[$i] -eq 'title') { & $title } else { Write-Host $right[$i] -ForegroundColor DarkGray }
    }
  } else {
    Write-Host '  ' -NoNewline; & $title
    Write-Host ''; Write-Host "  $where" -ForegroundColor DarkGray; Write-Host "  $Dir" -ForegroundColor DarkGray
  }
  Write-Host ''
  Write-Host $S.Top -ForegroundColor DarkGray
  if (-not (Has winget)) {
    Fail 'Falta winget, el instalador de aplicaciones de Windows' 'Instálalo desde https://apps.microsoft.com/detail/9NBLGGH4NNS1 y vuelve a pegar la línea.'
  }

  Section 'Programas'
  $pkgs = @()
  if (Has git) { Done "Git $(Get-Version git '--version' 'version (\d+\.\d+\.\d+)')" } else { $pkgs += , @('Git.Git', 'Git', 'incluye Git Bash, para los guiones del back') }
  if (Has gh) { Done "GitHub CLI $(Get-Version gh '--version' 'version (\d+\.\d+\.\d+)')" } else { $pkgs += , @('GitHub.cli', 'GitHub CLI', '') }
  # Node 22, el del back en su CI y en producción, instalado directo (sin gestor de versiones); uno más nuevo que ya tengas, también vale.
  $nodeMajor = [int](Get-Version node '--version' '^v(\d+)')
  if ($nodeMajor -ge 22) { Done "Node.js $((node --version) -replace '^v')" } else { $pkgs += , @('OpenJS.NodeJS.22', 'Node.js 22', 'directo, sin gestor de versiones') }
  if (-not $NoCode) {
    if (-not (Has docker)) {
      # Docker Desktop corre sobre WSL 2: si falta, se instala y hay que reiniciar una vez.
      wsl.exe --status *> $null
      if ($LASTEXITCODE -ne 0) {
        Info 'Docker necesita WSL 2' 'Windows pide permiso para instalarlo'
        Start-Process wsl.exe -ArgumentList '--install', '--no-distribution' -Verb RunAs -Wait
        Fail 'Hay que reiniciar la computadora' 'WSL 2 quedó instalado. Reinicia y vuelve a pegar la línea: sigue donde se quedó.'
      }
      $pkgs += , @('Docker.DockerDesktop', 'Docker Desktop', 'arranca sin abrir su ventana; se usa desde la terminal')
    }
  }
  if ($pkgs) { Install-Programs $pkgs }
  # npm y pnpm traen un .ps1 que PowerShell no ejecuta con la política de fábrica: RemoteSigned, solo para tu usuario.
  if (@('Restricted', 'AllSigned', 'Undefined') -contains "$(Get-ExecutionPolicy)") {
    try { Set-ExecutionPolicy -Scope CurrentUser RemoteSigned -Force -ErrorAction Stop; Done 'PowerShell ejecuta npm y pnpm' 'política RemoteSigned, solo para tu usuario' }
    catch { Warn 'No pude cambiar la política de PowerShell' 'Si npm o pnpm no arrancan aquí, úsalos desde Git Bash' }
  }
  if (-not $NoCode) {
    # Sin su bienvenida ni su ventana al arrancar, y sin arrancar con Windows: se enciende cuando hace falta (docker desktop start).
    $store = "$env:APPDATA\Docker\settings-store.json"
    $cfg = @{}
    if (Test-Path $store) { try { (Get-Content $store -Raw | ConvertFrom-Json).PSObject.Properties | ForEach-Object { $cfg[$_.Name] = $_.Value } } catch { } }
    $cfg['DisplayedOnboarding'] = $true; $cfg['OpenUIOnStartupDisabled'] = $true
    if (-not $cfg.ContainsKey('AutoStart')) { $cfg['AutoStart'] = $false }
    New-Item -ItemType Directory -Force (Split-Path $store) | Out-Null
    [IO.File]::WriteAllText($store, ($cfg | ConvertTo-Json -Depth 10), (New-Object Text.UTF8Encoding $false)) # sin BOM: Docker no lo acepta
    docker info *> $null
    if ($LASTEXITCODE -ne 0) {
      Task 'Arrancando Docker' 'Docker en marcha' 'docker' 'desktop start --timeout 240' 'Docker Desktop, sin su ventana' 'Ábrelo desde el menú Inicio y, cuando diga que está en marcha, vuelve a pegar la línea.'
    } else { Done "Docker $(docker version --format '{{.Server.Version}}' 2>$null)" 'Docker Desktop, en marcha' }
  }
  if (Has claude) { Done "Claude Code $(Get-Version claude '--version' '(\d+\.\d+\.\d+)')" }
  else {
    Task 'Instalando Claude Code' 'Claude Code' 'powershell.exe' '-NoProfile -ExecutionPolicy Bypass -Command "irm https://claude.ai/install.ps1 | iex"' 'en tu usuario (~\.local\bin)' 'Mira https://code.claude.com/docs/en/setup y vuelve a pegar la línea.'
    Update-Path
    if (-not (Has claude)) { Fail 'Claude Code no quedó instalado' 'Mira https://code.claude.com/docs/en/setup y vuelve a pegar la línea.' }
  }
  if ($env:CS_INSTALL_TOOLS_ONLY -eq '1') { Bar; Write-Host "$($S.End)  CS_INSTALL_TOOLS_ONLY: hasta aquí (las pruebas)." -ForegroundColor DarkGray; return }

  Section 'Cuenta de GitHub'
  gh auth status *> $null
  if ($LASTEXITCODE -ne 0) {
    # Sin terminal en su salida, gh no hace preguntas (en inglés): da un código y espera a que se autorice en el navegador. El
    # código se enseña aquí, copiado, y la página se abre sola.
    $out = "$Log.gh"
    Add-Content -Path $Log -Encoding UTF8 -Value "`n=== $(Get-Date -Format o) Inicio de sesión en GitHub`n$ gh auth login --web"
    $p = Start-Process gh -ArgumentList 'auth login --hostname github.com --git-protocol https --web' -NoNewWindow -PassThru `
      -RedirectStandardOutput $out -RedirectStandardError "$out.err"
    $null = $p.Handle
    $code = $null; $t0 = Get-Date; $i = 0
    while (-not $p.HasExited) {
      if (-not $code) {
        $m = [regex]::Match((Read-Shared $out) + (Read-Shared "$out.err"), 'code[: (]+([A-Z0-9]{4}-[A-Z0-9]{4})')
        if ($m.Success) {
          $code = $m.Groups[1].Value
          try { Set-Clipboard -Value $code } catch { }
          Info "Tu código de GitHub: $code" 'ya está copiado: pégalo en la página que se abre en el navegador y autoriza'
          Start-Process 'https://github.com/login/device'
          $t0 = Get-Date
        }
      } elseif ($Live) {
        Write-Host "`r$($Spin[$i % 4])  " -ForegroundColor DarkCyan -NoNewline
        Write-Host 'Esperando a que autorices en el navegador ' -NoNewline; Write-Host "$(Took $t0)   " -ForegroundColor DarkGray -NoNewline
        $i++
      }
      Start-Sleep -Milliseconds 150
    }
    $p.WaitForExit()
    if ($Live) { Write-Host ("`r" + (' ' * ([Console]::WindowWidth - 1)) + "`r") -NoNewline }
    $lines = @((Read-Shared $out) -split "`n") + @((Read-Shared "$out.err") -split "`n") | Where-Object { "$_".Trim() }
    if ($lines) { Add-Content -Path $Log -Encoding UTF8 -Value $lines }
    Remove-Item $out, "$out.err" -ErrorAction SilentlyContinue
    if ($p.ExitCode -ne 0) { Fail 'No se completó el inicio de sesión en GitHub' 'Vuelve a pegar la línea para intentarlo otra vez.' ($lines | Select-Object -Last 4) }
  }
  gh auth setup-git 2>$null | Out-Null
  Done "GitHub, con la cuenta $(gh api user --jq .login)" 'git usa esta misma cuenta'
  gh repo view "$Org/clinicsay-workspace" --json name *> $null
  if ($LASTEXITCODE -ne 0) { Fail "Tu cuenta no tiene acceso a $Org/clinicsay-workspace" 'Pídele al responsable técnico que te añada al equipo y vuelve a pegar la línea.' }

  Section 'Workspace'
  if (Test-Path "$Dir\.git") {
    if ($env:CS_REF) { git -C $Dir fetch --quiet origin $env:CS_REF 2>$null; git -C $Dir checkout --quiet $env:CS_REF 2>$null }
    git -C $Dir pull --ff-only --quiet 2>$null
    if ($LASTEXITCODE -eq 0) { Done 'clinicsay-workspace, al día' $Dir } else { Warn 'No pude traer lo último del workspace' "¿Cambios sin guardar u otra rama en $Dir? Sigo con lo que hay" }
  } else {
    New-Item -ItemType Directory -Force (Split-Path $Dir) -ErrorAction Stop | Out-Null
    $branch = if ($env:CS_REF) { " --branch $env:CS_REF" } else { '' }
    Task 'Descargando el workspace' 'clinicsay-workspace' 'gh' "repo clone $Org/clinicsay-workspace `"$Dir`" -- --quiet$branch" $Dir 'Comprueba tu conexión y vuelve a pegar la línea.'
  }

  # setup.mjs sigue en esta misma pantalla, con este registro: instala los proyectos y cierra con lo que hay que hacer después.
  Set-Location $Dir
  $env:CS_INSTALLER = '1'; $env:CS_INSTALL_LOG = $Log
  $env:CS_INSTALL_STARTED = [string][DateTimeOffset]::new($Started).ToUnixTimeMilliseconds()
  $setupArgs = @()
  if ($NoCode) { $setupArgs += '--no-code' }
  node setup.mjs @setupArgs
}

# Con irm | iex, un exit cerraría la ventana: todo va en una función y lo que se para ya lo dijo.
try { Install-ClinicSay }
catch {
  if ("$_" -ne 'clinicsay-stop') {
    Write-Host "$([char]0x25A0)  Se paró: $($_.Exception.Message)" -ForegroundColor DarkRed
    Write-Host "$([char]0x2514)  Vuelve a pegar la línea de instalación: sigue donde se quedó." -ForegroundColor DarkGray
  }
}
finally {
  Remove-Item Env:CS_INSTALLER, Env:CS_INSTALL_LOG, Env:CS_INSTALL_STARTED -ErrorAction SilentlyContinue
  try { [Console]::CursorVisible = $true } catch { }
}
