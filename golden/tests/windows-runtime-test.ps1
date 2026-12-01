# Golden Engine — Windows runtime test (run on a GitHub-hosted windows-2022 runner).
#
# Launches the REAL packaged Funkin.exe with Mesa's software OpenGL (the runner has no GPU). The runner
# does not deliver OS keyboard input to games, so input is generated INSIDE the game by golden.dev.AutoTest
# (environment variable GOLDEN_AUTOTEST=<route>), which dispatches real OpenFL keyboard events.
# Each route is a separate launch. Every check goes into results.json; the workflow turns each into
# its own step. Screenshots and the game logs are saved next to it.
#
# Usage: windows-runtime-test.ps1 -Bin <folder with Funkin.exe> -Out <results folder>
param([Parameter(Mandatory = $true)][string]$Bin, [Parameter(Mandatory = $true)][string]$Out)
$ErrorActionPreference = 'Continue'
New-Item -ItemType Directory -Force -Path $Out | Out-Null
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
$results = [ordered]@{}
$script:log = Join-Path $Out 'game.log'

function Save-Shot([string]$name) {
  try {
    $b = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
    $bmp = New-Object System.Drawing.Bitmap $b.Width, $b.Height
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.CopyFromScreen($b.Location, [System.Drawing.Point]::Empty, $b.Size)
    $bmp.Save((Join-Path $Out "$name.png"), [System.Drawing.Imaging.ImageFormat]::Png)
    $sum = 0; $n = 0
    for ($x = 0; $x -lt $b.Width; $x += 40) { for ($y = 0; $y -lt $b.Height; $y += 40) { $c = $bmp.GetPixel($x, $y); $sum += ($c.R + $c.G + $c.B) / 3; $n++ } }
    $g.Dispose(); $bmp.Dispose()
    return [math]::Round($sum / [math]::Max($n, 1), 1)
  } catch { Write-Host "screenshot failed: $_"; return -1 }
}
# Game log text with ANSI colour codes removed (the game's logger colours its labels).
function Log-Text { if (Test-Path $script:log) { return ((Get-Content $script:log -Raw -ErrorAction SilentlyContinue) -replace "\x1b\[[0-9;]*m", '') } return '' }
function Wait-For([string]$pattern, [int]$seconds) {
  $end = (Get-Date).AddSeconds($seconds)
  while ((Get-Date) -lt $end) { if ((Log-Text) -match $pattern) { return $true }; Start-Sleep -Milliseconds 500 }
  return $false
}
function Record([string]$name, [bool]$ok, [string]$detail = '') {
  $results[$name] = @{ ok = $ok; detail = $detail }
  Write-Host ("{0}  {1} {2}" -f ($(if ($ok) { 'PASS' } else { 'FAIL' })), $name, $detail)
}
function Run-Route([string]$route) {
  $script:log = Join-Path $Out "game-$route.log"
  $env:GOLDEN_AUTOTEST = $route
  return Start-Process -FilePath (Join-Path $Bin 'Funkin.exe') -WorkingDirectory $Bin -PassThru `
    -RedirectStandardOutput $script:log -RedirectStandardError (Join-Path $Out "game-$route-stderr.log")
}

# --- Package contents -------------------------------------------------------------------------
$required = @('Funkin.exe', 'assets', 'manifest', 'mods\_ModTemplate\README.md', 'assets\images\mainmenu\mods.png', 'README.txt', 'MODDING.md')
$missing = @($required | Where-Object { -not (Test-Path (Join-Path $Bin $_)) })
Record 'package_contents' ($missing.Count -eq 0) ("missing: " + ($missing -join ', '))
Write-Host "DLLs in package: $((Get-ChildItem -Path $Bin -Filter *.dll | ForEach-Object Name) -join ', ')"

# A throw-away test mod with a Lua script (removed at the end; the release zip never contains it).
$testMod = Join-Path $Bin 'mods\zz-windows-test'
New-Item -ItemType Directory -Force -Path (Join-Path $testMod 'scripts\lua') | Out-Null
'{"title":"Windows Test","api_version":"0.8.7","mod_version":"1.0.0"}' | Set-Content -Encoding ascii (Join-Path $testMod '_polymod_meta.json')
'function onCreate() print("LUAT windows lua ok song=" .. tostring(getSongName())) end' | Set-Content -Encoding ascii (Join-Path $testMod 'scripts\lua\wintest.lua')
$env:GALLIUM_DRIVER = 'llvmpipe'

# --- Route "mods": title -> main menu (keys) -> Mod Manager -> Esc -> still on the main menu -------
$p = Run-Route 'mods'
Start-Sleep -Seconds 5
Record 'process_started' (-not $p.HasExited) "pid $($p.Id)"
Record 'golden_engine_started' (Wait-For 'Golden Engine 0\.3\.0-rc1' 90) ''
Record 'reached_title' (Wait-For 'TitleState' 180) ''
Record 'renderer_detected' (Wait-For 'GL renderer:' 5) (([regex]::Match((Log-Text), 'GL renderer: [^\r\n]*')).Value)
Start-Sleep -Seconds 15
$m = Save-Shot '01-title'
Record 'title_not_black' ($m -gt 12) "mean=$m"
Record 'main_menu' (Wait-For 'AUTOTEST  main menu reached' 60) ''
Start-Sleep -Seconds 2
$m = Save-Shot '02-main-menu'
Record 'main_menu_not_black' ($m -gt 12) "mean=$m"
Record 'golden_menu_music' ((Log-Text) -match 'Menu music: goldenMenu') ''
Record 'mod_manager_opens' (Wait-For 'Mod Manager opened' 40) ''
Start-Sleep -Seconds 1
$null = Save-Shot '03-mod-manager'
Record 'back_to_main_menu' (Wait-For 'AUTOTEST  back at main menu' 40) ''
Record 'mods_route_done' (Wait-For 'AUTOTEST  done' 30) ''
$modsText = Log-Text
if (-not $p.HasExited) { Stop-Process -Id $p.Id -Force }
Start-Sleep -Seconds 2

# --- Route "play": title -> main menu -> Bopeebo plays (Lua test mod enabled) --------------------
$p = Run-Route 'play'
Record 'play_route_main_menu' (Wait-For 'AUTOTEST  main menu reached' 240) ''
Record 'song_started' (Wait-For 'started song at' 120) ''
Record 'lua_runs_on_windows' (Wait-For 'LUAT windows lua ok song=bopeebo' 30) ''
Start-Sleep -Seconds 5
$m = Save-Shot '04-gameplay'
Record 'gameplay_not_black' ($m -gt 12) "mean=$m"
Record 'play_route_done' (Wait-For 'AUTOTEST  done' 40) ''
Record 'still_running' (-not $p.HasExited) ''

$playText = Log-Text
if (-not $p.HasExited) { Stop-Process -Id $p.Id -Force }
Start-Sleep -Seconds 2

# --- Route "editors": hub -> Animation Studio (BF from the atlas) -> Event System -> Week -> Game Over -> Stage -> Character -> Note Skin -> Main Menu -> Song -> 3D --
$p = Run-Route 'editors'
Record 'editors_hub_opens' (Wait-For 'AUTOTEST  editors hub reached' 300) ''
Record 'animation_studio_opens' (Wait-For 'AUTOTEST  animation studio reached' 90) ''
Record 'boyfriend_imported_from_atlas' ((Log-Text) -match 'Boyfriend imported from the game atlas') ''
$m = Save-Shot '05-animation-studio'
Record 'animation_studio_not_black' ($m -gt 12) "mean=$m"
Record 'event_system_opens' (Wait-For 'AUTOTEST  event system reached' 90) ''
$m = Save-Shot '06-event-system'
Record 'event_system_not_black' ($m -gt 12) "mean=$m"
Record 'week_editor_opens' (Wait-For 'AUTOTEST  week editor reached' 60) ''
Record 'game_over_editor_opens' (Wait-For 'AUTOTEST  game over editor reached' 60) ''
Record 'stage_editor_opens' (Wait-For 'AUTOTEST  stage editor reached' 90) ''
$m = Save-Shot '07-stage-editor'
Record 'stage_editor_not_black' ($m -gt 12) "mean=$m"
Record 'character_editor_opens' (Wait-For 'AUTOTEST  character editor reached' 60) ''
Record 'note_skin_editor_opens' (Wait-For 'AUTOTEST  note skin editor reached' 60) ''
Record 'main_menu_editor_opens' (Wait-For 'AUTOTEST  main menu editor reached' 60) ''
$m = Save-Shot '08-main-menu-editor'
Record 'main_menu_editor_not_black' ($m -gt 12) "mean=$m"
Record 'dialogue_editor_opens' (Wait-For 'AUTOTEST  dialogue editor reached' 60) ''
$m = Save-Shot '09-dialogue-editor'
Record 'dialogue_editor_not_black' ($m -gt 12) "mean=$m"
Record 'dialogue_editor_keys' ((Wait-For 'AUTOTEST  dialogue editor keys sent' 30) -and ((Log-Text) -match 'Dialogue Editor: line 2 added') -and ((Log-Text) -match 'Dialogue Editor: line 1 of 2') -and ((Log-Text) -match 'Dialogue Editor: line 2 of 2') -and ((Log-Text) -match 'Dialogue Editor: line 2 animation')) 'P add line, A / D scroll, W animation'
Record 'song_lighting_opens' (Wait-For 'AUTOTEST  song lighting reached' 90) ''
Record 'model_viewer_opens' (Wait-For 'AUTOTEST  3d model viewer reached' 60) ''
Record 'editors_route_done' (Wait-For 'AUTOTEST  done' 60) ''

$text = $modsText + $playText + (Log-Text)
$crash = ([regex]::Matches($text, '(?i)(uncaught|null object reference|critical error)')).Count - ([regex]::Matches($text, '(?i)Enabling .*(uncaught|critical error)')).Count
Record 'no_uncaught_errors' ($crash -le 0) "count=$crash"
$autotestFail = ([regex]::Matches($text, 'AUTOTEST  FAILED[^\r\n]*') | ForEach-Object Value) -join ' | '
Record 'no_autotest_failures' ($autotestFail -eq '') $autotestFail

if (Test-Path (Join-Path $Bin 'logs')) { Copy-Item -Recurse (Join-Path $Bin 'logs') (Join-Path $Out 'crash-logs') }
if (-not $p.HasExited) { Stop-Process -Id $p.Id -Force }
Start-Sleep -Seconds 1
Remove-Item -Recurse -Force $testMod -ErrorAction SilentlyContinue
# Echo the important game log lines into the CI output (artifacts need a login to download).
foreach ($f in Get-ChildItem $Out -Filter 'game-*.log') {
  Write-Host "----- $($f.Name) (key lines) -----"
  Get-Content $f.FullName | Select-String -Pattern 'GOLDEN|AUTOTEST|State transition|started song|ERROR|rror|WARN|audio|Audio|OpenAL|TitleState' | Select-Object -First 80 | ForEach-Object { Write-Host $_.Line }
  Write-Host "----- last lines -----"
  Get-Content $f.FullName -Tail 15 | ForEach-Object { Write-Host $_ }
}
$results | ConvertTo-Json -Depth 4 | Set-Content (Join-Path $Out 'results.json')
$failed = @($results.Keys | Where-Object { -not $results[$_].ok })
Write-Host "`n$($results.Count - $failed.Count) passed, $($failed.Count) failed"
exit 0   # individual checks are evaluated by the workflow steps
