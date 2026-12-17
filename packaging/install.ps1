# Hyperbox installer for Windows: irm https://hyperbox.email/install.ps1 | iex
#
# It takes the release's Setup.exe for this PC's processor (x64, or ARM64: a beta), checks it
# against the release's SHA256SUMS, and runs it with no dialogs. Setup.exe installs Hyperbox for
# this user (%LocalAppData%\Hyperbox, no administrator), with the Microsoft C++ runtime when the
# PC lacks it, a Start menu and a desktop shortcut; the app then updates itself. It looks only at
# that install: an older one is updated, the same or a newer one left as it is. docs/install.md
# has the same steps by hand. Everything runs from the last line, so a cut download runs nothing.
#
# `iex` passes no arguments, so the options are environment variables (all optional):
#   $env:HYPERBOX_VERSION = 'X.Y.Z'    install this release, not the latest
#   $env:HYPERBOX_UNINSTALL = '1'      remove Hyperbox; the mail, settings and secrets stay
#   $env:HYPERBOX_FORCE = '1'          install also when the same or a newer version is installed
#   $env:HYPERBOX_RELEASE_BASE_URL     a mirror of https://github.com/daedlock/hyperbox/releases,
#                                      with the same layout: latest/download/<file>,
#                                      download/vX.Y.Z/<file>
# A downloaded copy takes them as parameters too: .\install.ps1 -Version X.Y.Z -Uninstall -Force
param(
    [string]$Version = $env:HYPERBOX_VERSION,
    [switch]$Uninstall = ($env:HYPERBOX_UNINSTALL -eq '1'),
    [switch]$Force = ($env:HYPERBOX_FORCE -eq '1')
)

$Repo = 'daedlock/hyperbox'
# Setup.exe's install: its folder and its entry in Settings > Apps (Velopack, packaging/windows).
$InstallDir = Join-Path $env:LOCALAPPDATA 'Hyperbox'
$UninstallKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\Hyperbox'

function Step([string]$Text) { Write-Host "  $Text" }
function Done([string]$Text) { Write-Host "  $Text" -ForegroundColor Green }
function Fail([string]$What, [string]$Next) {
    Write-Host "  $What" -ForegroundColor Red
    if ($Next) { Write-Host "  $Next" }
    throw 'Hyperbox was not installed.'
}

# The processor of Windows itself. An x64 PowerShell on an ARM PC runs under emulation and says
# AMD64 in its own environment; the system's environment in the registry has the real one.
function Get-HyperboxArch {
    $key = 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Environment'
    $arch = (Get-ItemProperty -Path $key -Name PROCESSOR_ARCHITECTURE -ErrorAction SilentlyContinue).PROCESSOR_ARCHITECTURE
    if (-not $arch) { $arch = $env:PROCESSOR_ARCHITECTURE }
    switch ($arch) {
        'AMD64' { return 'x86_64' }
        'ARM64' { return 'arm64' }
        default { return $null }
    }
}

# A text file of the release. GitHub serves release files as bytes, which Content then is.
function Get-Text([string]$Uri) {
    $content = (Invoke-WebRequest -UseBasicParsing -Uri $Uri).Content
    if ($content -is [byte[]]) { return [Text.Encoding]::UTF8.GetString($content) }
    return [string]$content
}

function Find-Line([string]$Text, [string]$Pattern) {
    return ($Text -split "`n" | ForEach-Object { $_.Trim() } | Where-Object { $_ -match $Pattern } | Select-Object -First 1)
}

function Get-InstalledVersion {
    $entry = Get-ItemProperty -Path $UninstallKey -ErrorAction SilentlyContinue
    if ($entry -and $entry.DisplayVersion) { return [string]$entry.DisplayVersion }
    return $null
}

function Install-Hyperbox {
    Write-Host ''
    Write-Host '  Hyperbox' -ForegroundColor Magenta -NoNewline
    Write-Host ' - hyper fast email client for the modern human, written in Rust'
    Write-Host ''

    # Windows PowerShell 5.1 offers TLS 1.0 first, and GitHub needs 1.2. Its download progress bar
    # makes Invoke-WebRequest many times slower.
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
    $ProgressPreference = 'SilentlyContinue'

    if ($env:OS -ne 'Windows_NT') {
        Fail 'This installer is for Windows.' 'On Linux and macOS: curl -fsSL https://hyperbox.email/install.sh | sh'
    }

    if ($Uninstall) {
        $update = Join-Path $InstallDir 'Update.exe'
        if (-not (Test-Path $update)) { Done 'Hyperbox is not installed.'; return }
        Step 'Removing Hyperbox'
        $p = Start-Process -FilePath $update -ArgumentList 'uninstall', '--silent' -Wait -PassThru
        if ($p.ExitCode -ne 0) {
            Fail "Hyperbox's uninstaller stopped with code $($p.ExitCode)." 'Remove it in Settings > Apps > Installed apps > Hyperbox.'
        }
        Done 'Hyperbox is removed.'
        Step "Your mail and settings stay in $env:USERPROFILE\.hyperbox; the secrets stay in the Credential Manager."
        return
    }

    $arch = Get-HyperboxArch
    if (-not $arch) {
        Fail "Hyperbox has no build for this processor ($env:PROCESSOR_ARCHITECTURE)." "It runs on x64 and ARM64 PCs. Tell us what you use: https://github.com/$Repo/issues"
    }
    # The system's ICU (icu.dll) came in Windows 10 1903 (build 18362); the ARM64 build needs
    # Windows 11 (build 22000).
    $build = [Environment]::OSVersion.Version.Build
    $needs = 18362
    if ($arch -eq 'arm64') { $needs = 22000 }
    if ($build -lt $needs) {
        if ($arch -eq 'arm64') { Fail 'Hyperbox for ARM64 needs Windows 11.' 'Update Windows, then run this again.' }
        Fail 'Hyperbox needs Windows 10 version 1903 or later.' 'Update Windows, then run this again.'
    }

    $releases = $env:HYPERBOX_RELEASE_BASE_URL
    if (-not $releases) { $releases = "https://github.com/$Repo/releases" }
    $releases = $releases.TrimEnd('/')
    $wanted = $Version
    if ($wanted) {
        $wanted = $wanted.TrimStart('v')
        if ($wanted -notmatch '^\d+\.\d+\.\d+$') { Fail "Version `"$Version`" is not X.Y.Z." 'For example: $env:HYPERBOX_VERSION = ''0.1.0''' }
        $base = "$releases/download/v$wanted"
    } else {
        $base = "$releases/latest/download"
    }

    Step 'Finding the release'
    try {
        $sums = Get-Text "$base/SHA256SUMS"
    } catch {
        if ($wanted) { Fail "Hyperbox could not download release $wanted." "Check the version on https://github.com/$Repo/releases and your network, then run this again." }
        Fail "Hyperbox could not download the list of files from $releases." 'Check your network, then run this again.'
    }
    $pattern = '^([0-9a-fA-F]{64}) +\*?(Hyperbox-(\d+\.\d+\.\d+)-windows-' + $arch + '-Setup\.exe)$'
    $line = Find-Line $sums $pattern
    # Releases before 0.1.63 kept the Windows sums only in SHA256SUMS-windows-<arch>.
    if (-not $line) {
        try { $line = Find-Line (Get-Text "$base/SHA256SUMS-windows-$arch") $pattern } catch { $line = $null }
    }
    if (-not $line) {
        Fail "This release has no Setup.exe for $arch." "See https://github.com/$Repo/releases"
    }
    $null = $line -match $pattern
    $expected = $Matches[1].ToLower()
    $file = $Matches[2]
    $release = $Matches[3]

    $installed = Get-InstalledVersion
    if ($installed -and -not $Force) {
        try { $newer = [version]$release -gt [version]$installed } catch { $newer = $true }
        if (-not $newer) {
            if ($installed -eq $release) { Done "Hyperbox $installed is installed: the latest." } else { Done "Hyperbox $installed is installed, newer than ${release}: it stays." }
            Step 'It updates itself. To install again: $env:HYPERBOX_FORCE = ''1'''
            return
        }
    }

    $tmp = Join-Path ([IO.Path]::GetTempPath()) ('hyperbox-install-' + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $tmp | Out-Null
    try {
        $setup = Join-Path $tmp $file
        Step "Downloading Hyperbox $release ($arch)"
        try {
            Invoke-WebRequest -UseBasicParsing -Uri "$base/$file" -OutFile $setup
        } catch {
            Fail "Hyperbox could not download $file." 'Check your network, then run this again.'
        }
        $actual = (Get-FileHash -Algorithm SHA256 -Path $setup).Hash.ToLower()
        if ($actual -ne $expected) {
            Fail "$file does not match SHA256SUMS: the download is damaged or was changed." "Nothing was installed. Run this again; if it happens again, tell us: https://github.com/$Repo/issues"
        }

        if ($installed) { Step "Updating Hyperbox $installed to $release" } else { Step "Installing Hyperbox $release" }
        $log = Join-Path $tmp 'setup.log'
        $p = Start-Process -FilePath $setup -ArgumentList '--silent', '--log', "`"$log`"" -Wait -PassThru
        if ($p.ExitCode -ne 0) {
            $kept = Join-Path ([IO.Path]::GetTempPath()) 'hyperbox-setup.log'
            if (Test-Path $log) { Copy-Item $log $kept -Force }
            Fail "Setup.exe stopped with code $($p.ExitCode)." "Its log is $kept. Download the installer by hand from https://hyperbox.email/download"
        }
    } finally {
        Remove-Item -Recurse -Force $tmp -ErrorAction SilentlyContinue
    }

    Done "Hyperbox $release is installed."
    Step 'It is in the Start menu and on the desktop, and it updates itself.'
    if ($arch -eq 'arm64') { Step "The ARM64 build is a beta: tell us what does not work: https://github.com/$Repo/issues" }
    Step 'To remove it: Settings > Apps > Installed apps > Hyperbox, or this installer with $env:HYPERBOX_UNINSTALL = ''1'''
    Write-Host ''
}

Install-Hyperbox
