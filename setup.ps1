# DLSS 5 fix for LarpMoreBetter 0.9.1
#
# What this script does:
#   install:  copies larp_runtime.dll to <LMB>\dlss5-fix and edits a few lines in <LMB>\lmb.toml
#   remove:   undoes both
# It does not need admin rights, downloads nothing and never touches LMB's own files.

param(
    [Parameter(Position = 0)][string]$LmbPath,
    [switch]$Remove,
    [ValidateSet('ask', 'on', 'off')][string]$TrueKeys = 'ask'
)

$ErrorActionPreference = 'Stop'

$LmbVersion = '0.9.1'
$DllHash = '611E50F653EA42DD378244A59351BFE41F9F1DFD4D1EA9E535E185BAAB13046C'
$HalHash = '66B97A85D0C9A94BA7425BC1725D70452F388AB5F7B114B9E2599E7C243782BB' # larp_hal.dll of LMB 0.9.1 (0.9.0 has the same one)
$FixFolder = 'dlss5-fix'
$ModelName = 'nvngx_dlssnr.dll'
$OpenNrBytes = 276162560 # openNR's FP16 build of version 310.9.16, the one unsigned file the engine loads
$OpenNrHash = 'CDFA6C1EC784867182164C7836F324F087B5C9F374D0C9FE46F54999FEABF3ED'
$OpenNrDriver = 61088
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

# Puts a line back to what it was before the fix
function Restore-Key($Lines, [string]$Backup, [string]$Section, [string]$Key) {
    $line = $null
    if (Test-Path -LiteralPath $Backup) {
        $before = (Read-Toml $Backup).Lines
        $old = Find-Key $before $Section $Key
        if ($old -ge 0) { $line = $before[$old] }
    }
    $at = Find-Key $Lines $Section $Key
    if ($at -ge 0) {
        if ($line) { $Lines[$at] = $line } else { $Lines.RemoveAt($at) }
    }
    elseif ($line) { Set-Key $Lines $Section $Key ($line -replace '^[^=]*=\s*', '') }
}

# ---- the card and its DLSS 5 file ----

function Get-Cards {
    try { return @(Get-CimInstance Win32_VideoController | ForEach-Object { @{ Name = [string]$_.Name; Driver = [string]$_.DriverVersion } }) }
    catch { return @() }
}

# 50 for RTX 50, 40 for RTX 20, 30 and 40, 0 if the name doesn't say
function Get-Series($Cards) {
    $series = 0
    foreach ($card in $Cards) {
        # Workstation cards of older series have numbers like 5000 too
        if ($card.Name -match 'Quadro|TITAN|\bAda\b|RTX\s*A\d|RTX\s*[234]0\d\d') { $series = 40 }
        elseif ($card.Name -match 'RTX\s*50\d\d|Blackwell') { return 50 }
    }
    return $series
}

# 61088 for driver 610.88. Windows writes it as 32.0.16.1088. 0 if it doesn't say
function Get-Driver($Cards) {
    foreach ($card in $Cards) {
        if ($card.Name -notmatch 'RTX') { continue }
        $digits = $card.Driver -replace '\D', ''
        if ($digits.Length -ge 5) { return [int]$digits.Substring($digits.Length - 5) }
    }
    return 0
}

# Whose file it is: 'openNR', 'NVIDIA', 'other', or $null if there is none
function Get-ModelKind([string]$File) {
    if (-not (Test-Path -LiteralPath $File)) { return $null }
    if ((Get-Item -LiteralPath $File).Length -eq $OpenNrBytes -and (Get-FileHash -LiteralPath $File -Algorithm SHA256).Hash -eq $OpenNrHash) { return 'openNR' }
    $signature = Get-AuthenticodeSignature -LiteralPath $File
    if ([string]$signature.Status -eq 'Valid' -and $signature.SignerCertificate.Subject -match 'NVIDIA') { return 'NVIDIA' }
    return 'other'
}

# The file LMB will take: the one lmb.toml names, or the first in the folders for this card
function Find-Model($Lines, [string]$Lmb, [int]$Series) {
    foreach ($key in 'LARP_DLSS_NR_PATH', 'LARP_DLSS_NR_DIR') {
        $at = Find-Key $Lines 'overrides' $key
        if ($at -lt 0 -or $Lines[$at] -notmatch '=\s*(?:"([^"]*)"|''([^'']*)'')') { continue }
        $named = if ($Matches[1]) { $Matches[1].Replace('\\', '\') } else { $Matches[2] }
        if (-not $named) { continue }
        if ((Split-Path -Leaf $named) -ne $ModelName) { $named = Join-Path $named $ModelName }
        if (-not [IO.Path]::IsPathRooted($named)) { $named = Join-Path $Lmb $named }
        if (Test-Path -LiteralPath $named) { return $named }
    }
    $folders = if ($Series -eq 40) { 'fp16', 'standard' } else { 'fp8', 'fp16', 'standard' }
    foreach ($folder in $folders) {
        $file = Join-Path $Lmb "bin\dlssnr\$folder\$ModelName"
        if (Test-Path -LiteralPath $file) { return $file }
    }
    return $null
}

# Says what is still missing. True if DLSS 5 has all it needs.
function Test-Model([int]$Series, $Kind, [string]$Lmb, [int]$Driver) {
    if ($Kind -eq 'openNR' -and $Driver -and $Driver -lt $OpenNrDriver) {
        Say ('Almost done. Your NVIDIA driver is {0}.{1:00}. DLSS 5 needs 610.88 or newer here, so update it first.' -f [math]::Floor($Driver / 100), ($Driver % 100)) 'Yellow'
        return $false
    }
    if ($Kind -eq 'openNR' -or ($Kind -eq 'NVIDIA' -and $Series -ne 40)) { return $true }

    if ($Series -eq 40 -and (Get-ModelKind (Join-Path $Lmb "bin\dlssnr\fp8\$ModelName")) -eq 'openNR') {
        Say "Almost done. Move $ModelName from bin\dlssnr\fp8 to bin\dlssnr\fp16, that's where LMB looks for it on your card." 'Yellow'
        return $false
    }
    if (-not $Kind) { Say "Almost done. One file is missing: $ModelName (it is not in this zip)." 'Yellow' }
    elseif ($Kind -eq 'NVIDIA') { Say "Almost done. Your $ModelName is NVIDIA's own, and that one only runs on RTX 50." 'Yellow' }
    else { Say "Almost done. DLSS 5 can't use your ${ModelName}: NVIDIA didn't sign it, and it's not the openNR build of 310.9.16 either." 'Yellow' }
    Say 'Put this one in your LMB folder:' 'Yellow'
    if ($Series -ne 40) { Say "  RTX 50:           NVIDIA's own file, in bin\dlssnr\fp8" 'White' }
    if ($Series -ne 50) {
        Say "  RTX 20, 30, 40:   openNR's FP16 build of 310.9.16 (276,162,560 bytes), in bin\dlssnr\fp16" 'White'
        Say '                    The README on GitHub says more about it.' 'White'
    }
    Say 'Then start larp-launcher.exe and press Play.' 'Yellow'
    return $false
}

# ---- TrueKeys ----

# The game folder LMB was set up with, or $null
function Get-GameFolder([string]$Lmb) {
    $file = Join-Path $Lmb 'larp-game-dir.txt'
    if (Test-Path -LiteralPath $file) {
        $dir = ([IO.File]::ReadAllText($file)).Trim()
        if ($dir -and (Test-Path -LiteralPath $dir)) { return $dir }
    }
    $file = Join-Path $Lmb 'moonshot-setup.json'
    if (Test-Path -LiteralPath $file) {
        $dir = $null
        try { $dir = [string]([IO.File]::ReadAllText($file) | ConvertFrom-Json).source.dir } catch { }
        if ($dir -and (Test-Path -LiteralPath $dir)) { return $dir }
    }
    return $null
}

function Test-TrueKeys([string]$Game) {
    if (-not $Game) { return $false }
    foreach ($file in 'amd_fidelityfx_loader_xbox.dll', 'amd_fidelityfx_loader_xbox_original.dll', 'truekeys.ini') {
        if (-not (Test-Path -LiteralPath (Join-Path $Game $file))) { return $false }
    }
    return $true
}

# LMB 0.9 has TrueKeys' files turn its own keyboard and mouse off, but never starts TrueKeys. The engine does,
# if this is on. Asked only when TrueKeys is there.
function Set-TrueKeys($Lines, [string]$Game, [string]$Backup) {
    if (-not (Test-TrueKeys $Game)) {
        Restore-Key $Lines $Backup 'overrides' 'LARP_TRUEKEYS'
        Restore-Key $Lines $Backup 'overrides' 'LARP_NATIVE_KBM_PASSTHROUGH'
        Say 'TrueKeys: not in your game folder, skipped. If you install it later, run this again.'
        return
    }
    $on = $TrueKeys
    while ($on -notin 'on', 'off') {
        Write-Host ''
        Say 'You have TrueKeys. Do you want to use it in LMB 0.9?' 'White'
        Say '  Y = TrueKeys   N = LMB''s own keyboard and mouse'
        $answer = (Read-Host '  Y or N').Trim()
        if ($answer -match '^(y|yes|t|tak)$') { $on = 'on' }
        if ($answer -match '^(n|no|nie)$') { $on = 'off' }
    }
    Set-Key $Lines 'overrides' 'LARP_TRUEKEYS' $(if ($on -eq 'on') { '"1"' } else { '"0"' })
    # Set to 0 it would keep TrueKeys off, set to 1 LMB's own keyboard and mouse
    $at = Find-Key $Lines 'overrides' 'LARP_NATIVE_KBM_PASSTHROUGH'
    if ($at -ge 0) { $Lines.RemoveAt($at) }
    if ($on -eq 'off') { Say "TrueKeys: off, LMB's own keyboard and mouse are on." 'Green'; return }
    Say 'TrueKeys: on' 'Green'
    if ([IO.File]::ReadAllText((Join-Path $Game 'truekeys.ini')) -match '(?m)^\s*vodka\s*=\s*on\b') {
        Say 'Your truekeys.ini says vodka = on. Change it to off for LMB.' 'Yellow'
    }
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
        if ($version) { Stop-Here "This is LMB $version. Update LMB to $LmbVersion first, then run this again. Nothing was changed." }
        Stop-Here "I can't tell which LMB version this is. The fix needs LMB $LmbVersion. Nothing was changed."
    }
    $hal = Join-Path $Lmb 'larp_hal.dll'
    if (-not (Test-Path -LiteralPath $hal) -or (Get-FileHash -LiteralPath $hal -Algorithm SHA256).Hash -ne $HalHash) {
        Stop-Here 'LMB is not ready yet. Open larp-launcher.exe, finish Native Setup, then run this again. Nothing was changed.'
    }

    $cards = @(Get-Cards)
    if ($cards.Count -and -not @($cards | Where-Object { $_.Name -match 'RTX' }).Count) { Say 'No NVIDIA RTX card found. DLSS 5 will not turn on without one.' 'Yellow' }
    $series = Get-Series $cards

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
    # DLSS 5 costs RTX 20, 30 and 40 a lot more, so it starts at half the size there. A size that is already set stays.
    if ($series -eq 40 -and (Find-Key $toml.Lines 'graphics' 'dlss_nr_scale') -lt 0) { Set-Key $toml.Lines 'graphics' 'dlss_nr_scale' '50' }
    Set-Key $toml.Lines 'overrides' 'LARP_RUNTIME_DLL' ('"' + $target.Replace('\', '\\') + '"')
    # The launcher turns DLSS 5 off if its file has no signature, and openNR's has none. The engine still loads
    # nothing but that exact file (by SHA-256) or one signed by NVIDIA.
    $model = Find-Model $toml.Lines $Lmb $series
    $kind = if ($model) { Get-ModelKind $model } else { $null }
    if ($kind -eq 'openNR' -or $series -ne 50) { Set-Key $toml.Lines 'overrides' 'LARP_DLSS_NR_VERIFY' '"0"' }
    else { Restore-Key $toml.Lines $backup 'overrides' 'LARP_DLSS_NR_VERIFY' }
    Set-TrueKeys $toml.Lines (Get-GameFolder $Lmb) $backup
    Write-Toml $config $toml
    Say 'Updated lmb.toml' 'Green'

    Write-Host ''
    if (-not (Test-SetupDone $Lmb)) {
        Say 'LMB was just updated, so the launcher will ask for Native Setup once more. Let it finish before you press Play.' 'Yellow'
    }
    if (Test-Model $series $kind $Lmb (Get-Driver $cards)) { Say 'Done. Start larp-launcher.exe and press Play.' 'Green' }
    if ($kind -eq 'openNR') { Say 'Keep DLSS frame generation at 2x or off. With this file DLSS 5 pauses above that.' }
    Say 'In the game: F10 > Overlay > Performance Overlay > Detailed. It should say DLSS 5.'
    Say 'For the look and the FPS: F10 > Labs > DLSS 5 Style and DLSS 5 Resolution.'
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
        foreach ($key in 'dlss_nr_model', 'dlss_nr_scale') {
            $at = Find-Key $toml.Lines 'graphics' $key
            if ($at -ge 0) { $toml.Lines.RemoveAt($at) }
        }
        foreach ($key in 'LARP_DLSS_NR_VERIFY', 'LARP_TRUEKEYS', 'LARP_NATIVE_KBM_PASSTHROUGH') {
            Restore-Key $toml.Lines (Join-Path $Lmb $BackupName) 'overrides' $key
        }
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
Write-Host '  DLSS 5 fix v1.3 for LarpMoreBetter 0.9.1' -ForegroundColor Cyan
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
