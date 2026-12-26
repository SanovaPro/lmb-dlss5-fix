# DLSS 5 fix for LarpMoreBetter 0.9.1
#
# What this script does:
#   install:  copies larp_runtime.dll to <LMB>\dlss5-fix and edits a few lines in <LMB>\lmb.toml
#   remove:   undoes both
# It does not need admin rights, downloads nothing and never touches LMB's own files.

param(
    [Parameter(Position = 0)][string]$LmbPath,
    [switch]$Remove
)

$ErrorActionPreference = 'Stop'

$LmbVersion = '0.9.1'
$DllHash = '7EB6E2CA73FA8DF5C409B27D1925F801C61EA97B491CA6D3CBC7FC1B2070CA87'
$HalHash = '66B97A85D0C9A94BA7425BC1725D70452F388AB5F7B114B9E2599E7C243782BB' # larp_hal.dll of LMB 0.9.1 (0.9.0 has the same one)
$FixFolder = 'dlss5-fix'
$BackupName = 'lmb.toml.before-dlss5-fix'

function Say([string]$Text, [string]$Color = 'Gray') { Write-Host "  $Text" -ForegroundColor $Color }
function Stop-Here([string]$Text) { Write-Host ''; Say $Text 'Red'; exit 1 }

# The user name stays out of the window, so a screenshot of it is safe to share.
function Hide-User([string]$Path) {
    if (-not $env:USERPROFILE) { return $Path }
    return [regex]::Replace($Path, [regex]::Escape($env:USERPROFILE), '~', 'IgnoreCase')
}

function Test-Lmb([string]$Dir) {
    if (-not $Dir) { return $false }
    return (Test-Path -LiteralPath (Join-Path $Dir 'larp-launcher.exe')) -and (Test-Path -LiteralPath (Join-Path $Dir 'lmb.toml'))
}

# What LMB says its version is, or $null. bin\version.json is from versions before 0.9.0 and can be left over.
function Get-LmbVersion([string]$Lmb) {
    foreach ($file in (Join-Path $Lmb 'release-manifest.json'), (Join-Path (Join-Path $Lmb 'bin') 'version.json')) {
        if (-not (Test-Path -LiteralPath $file)) { continue }
        $version = $null
        try { $version = (Get-Content -LiteralPath $file -Raw | ConvertFrom-Json).version } catch { }
        if ($version) { return ([string]$version).Trim().TrimStart('v') }
    }
    return $null
}

# LMB converts the game with the engine in tools. After an update the installed one is older until Native Setup runs again.
function Test-SetupDone([string]$Lmb) {
    $shipped = @('larp_runtime.dll', 'larp_runtime_znver5.dll' | ForEach-Object { Join-Path (Join-Path $Lmb 'tools') $_ } |
        Where-Object { Test-Path -LiteralPath $_ } | ForEach-Object { (Get-FileHash -LiteralPath $_ -Algorithm SHA256).Hash })
    if (-not $shipped.Count) { return $true }
    $installed = Join-Path $Lmb 'larp_runtime.dll'
    if (-not (Test-Path -LiteralPath $installed)) { return $false }
    return $shipped -contains (Get-FileHash -LiteralPath $installed -Algorithm SHA256).Hash
}

function Find-Lmb {
    # The folder this was unzipped into, or one above it
    $dir = $PSScriptRoot
    while ($dir) {
        if (Test-Lmb $dir) { return @($dir) }
        $dir = Split-Path -Parent $dir
    }
    Say 'Looking for your LMB folder, this can take a few seconds...'
    $places = @()
    foreach ($name in 'Desktop', 'MyDocuments', 'UserProfile') { $places += [Environment]::GetFolderPath($name) }
    $places += Join-Path ([Environment]::GetFolderPath('UserProfile')) 'Downloads'
    $skip = '^(Windows|Program Files.*|ProgramData|Recovery|PerfLogs|Users|System Volume Information|\$.*)$'
    foreach ($drive in [IO.DriveInfo]::GetDrives()) {
        if ($drive.DriveType -ne 'Fixed' -or -not $drive.IsReady) { continue }
        Get-ChildItem -LiteralPath $drive.RootDirectory.FullName -Directory -ErrorAction SilentlyContinue |
            Where-Object { $_.Name -notmatch $skip } | ForEach-Object { $places += $_.FullName }
    }
    $found = @()
    foreach ($place in ($places | Where-Object { $_ } | Select-Object -Unique)) {
        if (-not (Test-Path -LiteralPath $place)) { continue }
        Get-ChildItem -LiteralPath $place -Filter 'larp-launcher.exe' -File -Recurse -Depth 2 -ErrorAction SilentlyContinue |
            Where-Object { $_.DirectoryName -notmatch '[\\/]\.update-rollback([\\/]|$)' -and (Test-Lmb $_.DirectoryName) } |
            ForEach-Object { $found += $_.DirectoryName }
    }
    return @($found | Select-Object -Unique)
}

function Get-LmbFolder {
    if ($LmbPath) {
        $dir = $LmbPath.Trim().Trim('"')
        if (Test-Lmb $dir) { return (Resolve-Path -LiteralPath $dir).ProviderPath }
        Say 'That is not an LMB folder (it needs larp-launcher.exe and lmb.toml).' 'Yellow'
    }
    else {
        $found = @(Find-Lmb)
        if ($found.Count -eq 1) { return $found[0] }
        if ($found.Count -gt 1) {
            Say 'I found more than one LMB folder:'
            for ($i = 0; $i -lt $found.Count; $i++) { Say ('{0}. {1}' -f ($i + 1), (Hide-User $found[$i])) 'White' }
            while ($true) {
                $pick = Read-Host '  Which one? Type the number'
                $number = 0
                if ([int]::TryParse($pick, [ref]$number) -and $number -ge 1 -and $number -le $found.Count) { return $found[$number - 1] }
            }
        }
    }
    while ($true) {
        $dir = (Read-Host '  Drag your LMB folder into this window and press Enter').Trim().Trim('"')
        if (Test-Lmb $dir) { return (Resolve-Path -LiteralPath $dir).ProviderPath }
        Say 'That is not an LMB folder (it needs larp-launcher.exe and lmb.toml). Try again.' 'Yellow'
    }
}

function Wait-Closed {
    while (Get-Process -Name 'larp', 'larp-launcher' -ErrorAction SilentlyContinue) {
        Say 'The game or the launcher is still open.' 'Yellow'
        [void](Read-Host '  Close both and press Enter')
    }
}

# ---- lmb.toml ----

function Read-Toml([string]$Path) {
    $text = [IO.File]::ReadAllText($Path)
    $newline = "`n"
    if ($text.Contains("`r`n")) { $newline = "`r`n" }
    $lines = New-Object 'System.Collections.Generic.List[string]'
    foreach ($line in ($text -split "`r?`n")) { $lines.Add($line) }
    while ($lines.Count -and -not $lines[$lines.Count - 1].Trim()) { $lines.RemoveAt($lines.Count - 1) }
    return @{ Lines = $lines; NewLine = $newline }
}

function Write-Toml([string]$Path, $Toml) {
    $text = ($Toml.Lines -join $Toml.NewLine) + $Toml.NewLine
    [IO.File]::WriteAllText($Path, $text, (New-Object Text.UTF8Encoding($false)))
}

# First and last line of a section, or $null
function Find-Section($Lines, [string]$Section) {
    $start = -1
    for ($i = 0; $i -lt $Lines.Count; $i++) {
        if ($Lines[$i] -notmatch '^\s*\[') { continue }
        if ($start -ge 0) { return @($start, ($i - 1)) }
        if ($Lines[$i] -match ('^\s*\[\s*' + [regex]::Escape($Section) + '\s*\]')) { $start = $i }
    }
    if ($start -ge 0) { return @($start, ($Lines.Count - 1)) }
    return $null
}

function Find-Key($Lines, [string]$Section, [string]$Key) {
    $range = Find-Section $Lines $Section
    if (-not $range) { return -1 }
    for ($i = $range[0] + 1; $i -le $range[1]; $i++) {
        if ($Lines[$i] -match ('^\s*' + [regex]::Escape($Key) + '\s*=')) { return $i }
    }
    return -1
}

function Set-Key($Lines, [string]$Section, [string]$Key, [string]$Value) {
    $new = "$Key = $Value"
    $at = Find-Key $Lines $Section $Key
    if ($at -ge 0) { $Lines[$at] = $new; return }
    $range = Find-Section $Lines $Section
    if ($range) { $Lines.Insert($range[0] + 1, $new); return }
    if ($Lines.Count) { $Lines.Add('') }
    $Lines.Add("[$Section]")
    $Lines.Add($new)
}

# The style is a normal setting since v1.2, so F10 can change it. v1.0 and v1.1 kept it in [overrides],
# and LMB locks everything that is in there. The style that was set stays the same.
function Set-Style($Lines) {
    $old = Find-Key $Lines 'overrides' 'LARP_DLSS_NR_MODEL'
    if ($old -ge 0) {
        $style = 'natural'
        if ($Lines[$old] -match '=\s*["'']?\s*(0|a)\s*["'']?\s*(#.*)?$') { $style = 'default' }
        if ($Lines[$old] -match '=\s*["'']?\s*(2|c)\s*["'']?\s*(#.*)?$') { $style = 'cinematic' }
        $Lines.RemoveAt($old)
        Set-Key $Lines 'graphics' 'dlss_nr_model' ('"' + $style + '"')
    }
    elseif ((Find-Key $Lines 'graphics' 'dlss_nr_model') -lt 0) { Set-Key $Lines 'graphics' 'dlss_nr_model' '"natural"' }
}

# ---- install and remove ----

function Install-Fix([string]$Lmb) {
    $source = Join-Path $PSScriptRoot 'larp_runtime.dll'
    if (-not (Test-Path -LiteralPath $source)) { Stop-Here 'larp_runtime.dll is missing. Unzip the whole folder first, then run Install.bat again.' }
    if ((Get-FileHash -LiteralPath $source -Algorithm SHA256).Hash -ne $DllHash) { Stop-Here 'larp_runtime.dll is damaged. Download the zip again.' }

    $version = Get-LmbVersion $Lmb
    if ($version -ne $LmbVersion) {
        $newer = $false
        try { $newer = [version]($version -split '-')[0] -ge [version]$LmbVersion } catch { }
        if ($newer) { Stop-Here "This is LMB $version, but this fix is for LMB $LmbVersion. Check GitHub for a newer one. Nothing was changed." }
        if ($version -eq '0.9.0') { Stop-Here "This is LMB 0.9.0. Update LMB to $LmbVersion first, or use v1.0 of this fix. Nothing was changed." }
        if ($version) { Stop-Here "This is LMB $version. Update LMB to $LmbVersion first, then run this again. Nothing was changed." }
        Stop-Here "I can't tell which LMB version this is. The fix needs LMB $LmbVersion. Nothing was changed."
    }
    $hal = Join-Path $Lmb 'larp_hal.dll'
    if (-not (Test-Path -LiteralPath $hal) -or (Get-FileHash -LiteralPath $hal -Algorithm SHA256).Hash -ne $HalHash) {
        Stop-Here 'LMB is not ready yet. Open larp-launcher.exe, finish Native Setup, then run this again. Nothing was changed.'
    }

    $cards = @()
    try { $cards = @(Get-CimInstance Win32_VideoController | ForEach-Object { $_.Name }) } catch { }
    if ($cards.Count -and -not ($cards -match 'RTX')) { Say 'No NVIDIA RTX card found. DLSS 5 will not turn on without one.' 'Yellow' }

    $folder = Join-Path $Lmb $FixFolder
    $target = Join-Path $folder 'larp_runtime.dll'
    if (-not (Test-Path -LiteralPath $folder)) { [void](New-Item -ItemType Directory -Path $folder) }
    Copy-Item -LiteralPath $source -Destination $target -Force
    Say 'Copied larp_runtime.dll' 'Green'

    $config = Join-Path $Lmb 'lmb.toml'
    $backup = Join-Path $Lmb $BackupName
    if (-not (Test-Path -LiteralPath $backup)) { Copy-Item -LiteralPath $config -Destination $backup }
    $toml = Read-Toml $config
    Set-Key $toml.Lines 'graphics' 'dlss_nr' 'true'
    Set-Style $toml.Lines
    Set-Key $toml.Lines 'overrides' 'LARP_RUNTIME_DLL' ('"' + $target.Replace('\', '\\') + '"')
    Write-Toml $config $toml
    Say 'Updated lmb.toml' 'Green'

    $models = Join-Path (Join-Path $Lmb 'bin') 'dlssnr'
    $have = @('fp8', 'fp16', 'standard' | Where-Object { Test-Path -LiteralPath (Join-Path (Join-Path $models $_) 'nvngx_dlssnr.dll') })
    Write-Host ''
    if (-not (Test-SetupDone $Lmb)) {
        Say 'LMB was just updated, so the launcher will ask for Native Setup once more. Let it finish before you press Play.' 'Yellow'
    }
    if ($have.Count) {
        Say 'Done. Start larp-launcher.exe and press Play.' 'Green'
    }
    else {
        Say 'Almost done. One file is missing: nvngx_dlssnr.dll (it is not in this zip).' 'Yellow'
        Say 'Put it in your LMB folder, in:' 'Yellow'
        Say '  bin\dlssnr\fp8     for RTX 50' 'White'
        Say '  bin\dlssnr\fp16    for RTX 20, 30 and 40' 'White'
        Say 'Then start larp-launcher.exe and press Play.' 'Yellow'
    }
    Say 'In the game: F10 > Overlay > Performance Overlay > Detailed. It should say DLSS 5.'
    Say 'Pick the look in F10 > Labs > DLSS 5 Style.'
    Say 'Run Uninstall.bat before you update LMB.'
}

function Remove-Fix([string]$Lmb) {
    $config = Join-Path $Lmb 'lmb.toml'
    $toml = Read-Toml $config
    $at = Find-Key $toml.Lines 'overrides' 'LARP_RUNTIME_DLL'
    if ($at -ge 0 -and $toml.Lines[$at] -match [regex]::Escape($FixFolder)) {
        $toml.Lines.RemoveAt($at)
        $at = Find-Key $toml.Lines 'overrides' 'LARP_DLSS_NR_MODEL'
        if ($at -ge 0 -and $toml.Lines[$at] -match '=\s*["'']?1["'']?\s*$') { $toml.Lines.RemoveAt($at) }
        $at = Find-Key $toml.Lines 'graphics' 'dlss_nr_model'
        if ($at -ge 0) { $toml.Lines.RemoveAt($at) }
        Set-Key $toml.Lines 'graphics' 'dlss_nr' 'false'
        Write-Toml $config $toml
        Say 'Updated lmb.toml' 'Green'
    }
    else { Say 'lmb.toml does not use the fix, so it was left alone.' }

    $folder = Join-Path $Lmb $FixFolder
    $target = Join-Path $folder 'larp_runtime.dll'
    if (Test-Path -LiteralPath $target) { Remove-Item -LiteralPath $target -Force; Say 'Removed larp_runtime.dll' 'Green' }
    if ((Test-Path -LiteralPath $folder) -and -not (Get-ChildItem -LiteralPath $folder -Force)) { Remove-Item -LiteralPath $folder -Force }
    $backup = Join-Path $Lmb $BackupName
    if (Test-Path -LiteralPath $backup) { Remove-Item -LiteralPath $backup -Force }
    Write-Host ''
    Say 'Done. LMB uses its normal version again.' 'Green'
}

Write-Host ''
Write-Host '  DLSS 5 fix v1.2 for LarpMoreBetter 0.9.1' -ForegroundColor Cyan
Write-Host ''
try {
    $lmb = Get-LmbFolder
    Say ('LMB folder: ' + (Hide-User $lmb)) 'White'
    Wait-Closed
    if ($Remove) { Remove-Fix $lmb } else { Install-Fix $lmb }
}
catch {
    Stop-Here ('Something went wrong: ' + (Hide-User $_.Exception.Message))
}
