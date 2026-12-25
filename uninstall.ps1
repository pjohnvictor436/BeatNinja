# BeatNinja uninstaller for DaVinci Resolve on Windows.
#   irm https://raw.githubusercontent.com/pjohnvictor436/BeatNinja/main/uninstall.ps1 | iex
# It removes BeatNinja and everything it made: the program, the menu entry, the saved licence, song analyses,
# problem reports, tips and logs. No internet needed. Your key stays yours: reinstall and BeatNinja is licensed again.
# It never asks for an admin password and touches nothing outside your own user folder (and song analyses beside your songs).

function Uninstall-BeatNinja {
    $appdata = if ($env:BN_APPDATA) { $env:BN_APPDATA } else { $env:APPDATA }
    $bn      = Join-Path $appdata 'BeatNinja'
    $scripts = Join-Path $appdata 'Blackmagic Design\DaVinci Resolve\Support\Fusion\Scripts'

    # BeatNinja DEV (the developer's own copy) shares the analyzer, the models and the licence; it is left working.
    $dev = [bool](Get-ChildItem (Join-Path $scripts 'Utility\BeatNinja') -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -like 'BeatNinja DEV*.py' -or $_.Name -like 'DEV *.py' })

    # ---- 1. the program, its menu entries and its own files ----
    if ($dev) {
        Get-ChildItem $bn -ErrorAction SilentlyContinue |
            Where-Object { 'analyzer', 'models', 'licence.key', 'caches', 'reports', 'tips.json' -notcontains $_.Name } |
            Remove-Item -Recurse -Force
    } elseif (Test-Path $bn) {
        Remove-Item -Recurse -Force $bn
    }
    if (Test-Path $scripts) {
        Get-ChildItem $scripts -Recurse -Filter 'BeatNinja*.py' -ErrorAction SilentlyContinue |
            Where-Object { $_.Name -notlike 'BeatNinja DEV*' } | Remove-Item -Force
        Get-ChildItem $scripts -Directory -Recurse -Filter 'BeatNinja' -ErrorAction SilentlyContinue |
            Where-Object { -not (Get-ChildItem $_.FullName -Force) } | Remove-Item -Force
    }

    # ---- 2. song analyses beside your songs (in your usual media folders), and BeatNinja's logs ----
    if (-not $dev) {
        $count = 0
        $userHome = if ($env:BN_USERPROFILE) { $env:BN_USERPROFILE } else { $env:USERPROFILE }   # BN_USERPROFILE: sandbox tests
        $roots = 'Music', 'Videos', 'Documents', 'Desktop', 'Downloads' | ForEach-Object { Join-Path $userHome $_ }
        foreach ($root in $roots) {
            if (Test-Path $root) {
                # Checked by name here: Windows PowerShell 5.1 ignores -Include together with -LiteralPath and lists EVERY file
                Get-ChildItem -LiteralPath $root -Recurse -File -ErrorAction SilentlyContinue |
                    Where-Object { $_.Name -like '*_AVE_CACHE.json' -or $_.Name -like '*.beatninja' } |
                    ForEach-Object { Remove-Item -LiteralPath $_.FullName -Force; $count++ }
            }
        }
        $docs = if ($env:BN_USERPROFILE) { Join-Path $userHome 'Documents' } else { [Environment]::GetFolderPath('MyDocuments') }
        $songsDir = Join-Path $docs 'BeatNinja Songs'
        if ((Test-Path $songsDir) -and -not (Get-ChildItem -LiteralPath $songsDir -Force -ErrorAction SilentlyContinue)) {
            Remove-Item -LiteralPath $songsDir -Force -ErrorAction SilentlyContinue
        }
        if ($count -gt 0) { Write-Host "Removed $count song analysis files." }
        foreach ($logs in (Join-Path $docs 'AVE Logs'), (Join-Path $docs 'Trimmer Logs')) {
            if (Test-Path $logs) { Remove-Item -Recurse -Force $logs }
        }
    }

    Write-Host ''
    Write-Host 'BeatNinja is removed from this PC.'
    if ($dev) { Write-Host 'BeatNinja DEV is still here, with the analyzer, models, licence and song analyses it uses.' }
    Write-Host 'If DaVinci Resolve is open, restart it to clear the Scripts menu.'
}

Uninstall-BeatNinja
