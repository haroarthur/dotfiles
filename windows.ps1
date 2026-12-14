# Installs WSL Ubuntu and writes %USERPROFILE%\.wslconfig. Self-contained, so it runs before any clone
# exists, and safe to run again.

$ErrorActionPreference = 'Stop'
$distro = 'Ubuntu-24.04'

# wsl.exe answers in UTF-16, which PowerShell hands over with embedded NULs.
$installed = wsl.exe --list --quiet 2>$null | ForEach-Object { ($_ -replace "`0", '').Trim() }
if ($installed -contains $distro) {
  Write-Host "$distro is already installed"
} else {
  # Needs an administrator; reboot before opening it for the first time.
  wsl.exe --install -d $distro
}

$wslConfig = "[wsl2]`nmemory=18GB`nswap=4GB`n`n[experimental]`nautoMemoryReclaim=gradual`n"
[IO.File]::WriteAllText((Join-Path $env:USERPROFILE '.wslconfig'), $wslConfig, (New-Object System.Text.UTF8Encoding($false)))
Write-Host 'Wrote .wslconfig. Next, inside Ubuntu: README.md, "A new machine".'
