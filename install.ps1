# BeatNinja installer for DaVinci Resolve on Windows 10/11 (64-bit).
#   irm https://raw.githubusercontent.com/pjohnvictor436/BeatNinja/main/install.ps1 | iex
# It installs (or updates) BeatNinja: every old version is removed first. It never asks for an admin password and
# installs nothing outside your own user folder. A PC that is already licensed gets its licence back by itself.
# Test a release before uploading it:  $env:BN_ZIP = "C:\path\BeatNinja-win.zip"   (and $env:BN_APPDATA for a sandbox)

function Install-BeatNinja {
    $ErrorActionPreference = 'Stop'
    $ProgressPreference = 'SilentlyContinue'
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

    $repo     = 'pjohnvictor436/BeatNinja'
    $appdata  = if ($env:BN_APPDATA) { $env:BN_APPDATA } else { $env:APPDATA }
    $bn       = Join-Path $appdata 'BeatNinja'
    $scripts  = Join-Path $appdata 'Blackmagic Design\DaVinci Resolve\Support\Fusion\Scripts'
    $menu     = Join-Path $scripts 'Utility\BeatNinja'     # Workspace > Scripts > BeatNinja > BeatNinja (all pages)
    $resolve  = Join-Path $env:ProgramFiles 'Blackmagic Design\DaVinci Resolve\Resolve.exe'
    $server   = if ($env:BN_SERVER) { $env:BN_SERVER } else { 'https://beatninja-licence.beatninja.workers.dev' }
    $pyLink   = 'https://www.python.org/downloads/windows/'

    function Say($text) { Write-Host $text }
    function Stop-Install($text) { Write-Host ''; Write-Host "BeatNinja: $text" -ForegroundColor Yellow; throw 'BN_STOP' }

    # ---- checks (nothing is installed until these pass) ----
    if (-not [Environment]::Is64BitOperatingSystem -or $env:PROCESSOR_ARCHITECTURE -ne 'AMD64') {
        Stop-Install 'BeatNinja needs 64-bit Windows on an Intel or AMD processor.' }
    if ([Environment]::OSVersion.Version.Major -lt 10) { Stop-Install 'BeatNinja needs Windows 10 or 11.' }

    $resolveVer = ''
    if (Test-Path $resolve) { $resolveVer = (Get-Item $resolve).VersionInfo.ProductVersion }

    # Which Python can Resolve run BeatNinja with? Resolve for Windows uses a python.org Python 3.11 to 3.15.
    $pyOk = ''
    $pyExe = ''
    foreach ($v in '311', '312', '313', '314', '315') {
        foreach ($root in (Join-Path $env:LOCALAPPDATA "Programs\Python\Python$v"), (Join-Path $env:ProgramFiles "Python$v")) {
            $cand = Join-Path $root 'python.exe'
            if (Test-Path $cand) { $pyOk = "Python 3.$($v.Substring(1))"; $pyExe = $cand }
        }
    }

    # Check Windows 11 Smart App Control (1 = Enforcement ON blocks unsigned .pyd/.exe binaries).
    $sacOn = $false
    try {
        $sacState = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\CI\Policy' -Name VerifiedAndReputablePolicyState -ErrorAction Stop).VerifiedAndReputablePolicyState
        if ($sacState -eq 1) { $sacOn = $true }
    } catch { }
    $useBc = [bool]($env:BN_FORCE_BC -eq '1' -or $sacOn)

    function Get-BNMachine {
        $guid = (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Cryptography' -Name MachineGuid).MachineGuid
        $sha = [Security.Cryptography.SHA256]::Create()
        $hash = $sha.ComputeHash([Text.Encoding]::UTF8.GetBytes('BN2W:' + $guid.ToLower()))
        return (-join ($hash | ForEach-Object { $_.ToString('x2') })).Substring(0, 32)
    }

    function Install-FromZip($zipFile, $destDir) {
        $tmpNew = Join-Path (Split-Path $zipFile) ('new-' + [Guid]::NewGuid().ToString('N').Substring(0, 6))
        Expand-Archive -Path $zipFile -DestinationPath $tmpNew -Force
        if (-not (Test-Path (Join-Path $tmpNew 'BeatNinja.py'))) { Stop-Install 'the download was incomplete. Run the line again.' }
        $keep = 'licence.key', 'caches', 'reports', 'tips.json'
        foreach ($k in $keep) { if (Test-Path (Join-Path $destDir $k)) { Move-Item (Join-Path $destDir $k) (Join-Path $tmpNew "$k.keep") } }
        if (Test-Path $destDir) { Remove-Item -Recurse -Force $destDir }
        foreach ($k in $keep) {
            if (Test-Path (Join-Path $tmpNew "$k.keep")) {
                if (Test-Path (Join-Path $tmpNew $k)) { Remove-Item -Recurse -Force (Join-Path $tmpNew $k) }
                Move-Item (Join-Path $tmpNew "$k.keep") (Join-Path $tmpNew $k)
            }
        }
        New-Item -ItemType Directory -Force (Split-Path $destDir) | Out-Null
        Move-Item $tmpNew $destDir
        Get-ChildItem $destDir -Recurse -File | Unblock-File
    }

    # ---- download and install into your user folder ----
    $tmp = Join-Path ([IO.Path]::GetTempPath()) ('bn-install-' + [Guid]::NewGuid().ToString('N').Substring(0, 8))
    New-Item -ItemType Directory -Force $tmp | Out-Null
    try {
        # 1. Always prefer Nuitka (.pyd/.exe) when Smart App Control allows it.
        $installedMode = ''
        if (-not $useBc) {
            $zip = Join-Path $tmp 'bn.zip'
            if ($env:BN_ZIP) {
                Copy-Item $env:BN_ZIP $zip
            } else {
                Say 'Downloading BeatNinja...'
                try { Invoke-WebRequest -UseBasicParsing "https://github.com/$repo/releases/latest/download/BeatNinja-win.zip" -OutFile $zip }
                catch { Stop-Install 'the download failed. Check the internet connection and run the line again.' }
            }
            Say 'Installing...'
            Install-FromZip $zip $bn
            $installedMode = 'nuitka'
            # Smoke-test the compiled .pyd if this PC has a matching Python.
            if ($pyExe) {
                $testOut = & $pyExe -c "import sys; sys.path.insert(0, r'$bn'); import bn_brain" 2>&1
                if ($LASTEXITCODE -ne 0 -and "$testOut" -match 'Application Control policy') {
                    Say 'Windows Smart App Control blocked the native binary; switching to compatible protected runtime...'
                    $useBc = $true
                }
            }
        }

        # 2. Automatic fallback for Windows 11 PCs with Smart App Control ON (protected bytecode).
        if ($useBc) {
            $bcZip = Join-Path $tmp 'bn-bc.zip'
            if ($env:BN_BC_ZIP) {
                Copy-Item $env:BN_BC_ZIP $bcZip
            } else {
                Say 'Windows 11 Smart App Control is ON. Downloading the compatible BeatNinja package...'
                $key = if ($env:BN_KEY) { $env:BN_KEY.Trim() } else { (Read-Host 'Enter your BeatNinja key (BN-XXXX-XXXX-XXXX-XXXX)').Trim() }
                if (-not $key) {
                    Stop-Install 'A licence key is needed for the Smart App Control fallback download. You can also turn Smart App Control Off in Windows Security > App & browser control and run the install line again.'
                }
                try {
                    $machine = Get-BNMachine
                    $bcBody = @{ key = $key; machine = $machine } | ConvertTo-Json -Compress
                    Invoke-WebRequest -UseBasicParsing -Method Post -Uri "$server/v1/win-bc" -ContentType 'application/json' -Body $bcBody -OutFile $bcZip -TimeoutSec 120
                } catch {
                    $errMsg = ''
                    try {
                        $resp = $_.Exception.Response
                        if ($resp) {
                            $sr = New-Object IO.StreamReader($resp.GetResponseStream())
                            $raw = $sr.ReadToEnd(); $sr.Close()
                            $parsed = $raw | ConvertFrom-Json
                            if ($parsed.message) { $errMsg = $parsed.message }
                        }
                    } catch { }
                    if (-not $errMsg) { $errMsg = "couldn't download the compatible package right now." }
                    Stop-Install "$errMsg You can also turn Smart App Control Off in Windows Security > App & browser control and run the install line again."
                }
            }
            Say 'Installing...'
            Install-FromZip $bcZip $bn
            $installedMode = 'bytecode'
            if ($pyExe -and -not $env:BN_NO_PIP) {
                Say 'Checking audio engine packages...'
                & $pyExe -m pip install --quiet 'numpy==1.26.4' onnxruntime soundfile soxr | Out-Null
            }
        }

        # old menu entries anywhere in Resolve's Scripts; BeatNinja DEV is left alone
        if (Test-Path $scripts) {
            Get-ChildItem $scripts -Recurse -Filter '*.py' -ErrorAction SilentlyContinue |
                Where-Object { ($_.Name -like 'BeatNinja*.py') -and ($_.Name -notlike 'BeatNinja DEV*') -and ($_.Name -notlike 'DEV *') } |
                Remove-Item -Force
        }
        New-Item -ItemType Directory -Force $menu | Out-Null
        Copy-Item (Join-Path $bn 'BeatNinja.py') (Join-Path $menu 'BeatNinja.py') -Force

        # No saved licence? Ask the licence server whether this PC is already licensed (a reinstall), so no key is typed again.
        $restored = $false
        if (-not (Test-Path (Join-Path $bn 'licence.key')) -and -not $env:BN_NO_RESTORE) {
            try {
                $machine = Get-BNMachine
                $os = (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion').ProductName
                $body = @{ machine = $machine; mac_name = $env:COMPUTERNAME; macos = "$os ($([Environment]::OSVersion.Version))"; resolve = $resolveVer } | ConvertTo-Json -Compress
                $reply = Invoke-RestMethod -Method Post -Uri "$server/v1/restore" -ContentType 'application/json' -Body $body -TimeoutSec 10
                if ($reply.licence -match '^BN2\.[A-Za-z0-9_=-]+\.[A-Za-z0-9_=-]+$') {
                    $saved = @{ licence = $reply.licence; seen = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds() } | ConvertTo-Json -Compress
                    [IO.File]::WriteAllText((Join-Path $bn 'licence.key'), $saved)
                    $restored = $true
                }
            } catch { }
        }
    } finally {
        Remove-Item -Recurse -Force $tmp -ErrorAction SilentlyContinue
    }

    # ---- what next, in plain words ----
    $version = (Get-Content (Join-Path $bn 'VERSION') -ErrorAction SilentlyContinue | Select-Object -First 1)
    Say ''
    Say "BeatNinja $version is installed."
    if (-not $resolveVer) {
        Say ''
        Say 'Note: DaVinci Resolve was not found in Program Files. BeatNinja runs inside DaVinci Resolve.'
    }
    if (-not $pyOk) {
        Say ''
        Say 'One more step: DaVinci Resolve needs Python to run plugins like BeatNinja.'
        Say "  1. Download Python 3.13 from python.org (official, free): $pyLink"
        Say '  2. Open it and tick "Add python.exe to PATH" on the first screen, then Install Now.'
        Say '  3. Restart DaVinci Resolve.'
    }
    Say ''
    Say 'Open DaVinci Resolve, then Workspace > Scripts > BeatNinja > BeatNinja.'
    if ($restored) {
        Say "This PC is already licensed, so there's no key to type."
    } elseif (-not (Test-Path (Join-Path $bn 'licence.key'))) {
        Say "This PC isn't licensed yet. Open the Licence tab, paste your key (BN-XXXX-XXXX-XXXX-XXXX) and press Activate."
    }
}

try { Install-BeatNinja } catch { if ("$_" -ne 'BN_STOP') { Write-Host "BeatNinja: the install stopped ($_). Run the line again." -ForegroundColor Yellow } }
