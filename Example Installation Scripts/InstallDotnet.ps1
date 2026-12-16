$ErrorActionPreference = "Stop"

### Specifies the Dotnet version, minimum is v6
# Dotnet 11.0.1
$dotnetVersion = "11.0.1"

# Dotnet 10.0.16
# $dotnetVersion = "10.0.16"

# Dotnet 10.0.10, an old version that is not installed by platform
# $dotnetVersion = "10.0.10"
    
# Dotnet 8.0.34
# $dotnetVersion = "8.0.34"

### Specifies the variables 
$workingDirectory = $env:Temp
$dotnetInstallDirectory = "C:\Dotnet"
$x86arch = "x86"
$x86InstallDirectory = Join-Path $dotnetInstallDirectory $x86arch
$x86EnvironmentName = "DOTNET_ROOT(x86)"
$x64arch = "x64"
$x64InstallDirectory = Join-Path $dotnetInstallDirectory $x64arch
$x64EnvironmentName = "DOTNET_ROOT"

### Action
Set-Location $workingDirectory

# Configure IIS
Install-WindowsFeature -Name Web-Server, Web-Default-Doc, Web-Static-Content, Web-Http-Errors, Web-Http-Logging, Web-Request-Monitor, Web-Filtering, Web-Mgmt-Console -IncludeManagementTools

# Install Dotnet as private
$dotnetExecutable = Join-Path $x86InstallDirectory "dotnet.exe"

if (Test-Path $dotnetExecutable) {
    # Assume the x86 and x64 runtimes are always installed together; use the x86 host to determine whether installation can be skipped.
    $runtimes = @(& $dotnetExecutable --list-runtimes)
    if ($LASTEXITCODE -ne 0) {
        Write-Host "dotnet --list-runtimes failed with exit code $LASTEXITCODE."
        exit 1
    }

    $escapedVersion = [regex]::Escape($dotnetVersion)
    $hasExactRuntimes =
        ($runtimes -match "^Microsoft\.NETCore\.App\s+$escapedVersion\s+\[").Count -gt 0 -and
        ($runtimes -match "^Microsoft\.AspNetCore\.App\s+$escapedVersion\s+\[").Count -gt 0

    if ($hasExactRuntimes) {
        Write-Host "$dotnetVersion already installed by the platform. Skipping..."
        exit
    } else {
        Write-Host "Different version already installed"
        exit 1
    }
}

# Download
$dotnetInstallScript = Join-Path $workingDirectory "dotnet-install.ps1"
Invoke-WebRequest -UseBasicParsing -Uri 'https://dot.net/v1/dotnet-install.ps1' -OutFile $dotnetInstallScript

# Install
Write-Host "Installing dotnet $dotnetVersion using install script..."

& $dotnetInstallScript -Runtime aspnetcore -Architecture $x86arch -Version $dotnetVersion -InstallDir $x86InstallDirectory -NoPath

& $dotnetInstallScript -Runtime aspnetcore -Architecture $x64arch -Version $dotnetVersion -InstallDir $x64InstallDirectory -NoPath

Write-Host "Dotnet installed successfully."

# set the environment
$existingValue = [System.Environment]::GetEnvironmentVariable($x86EnvironmentName, "Machine")
if ($existingValue -eq $x86InstallDirectory) {
    Write-Host "System environment variable '$x86EnvironmentName' is already set to '$x86InstallDirectory'. Skipping."
} else {
    [System.Environment]::SetEnvironmentVariable($x86EnvironmentName, $x86InstallDirectory, "Machine")
    Write-Host "System environment variable '$x86EnvironmentName' set to '$x86InstallDirectory'."

    # Reset IIS to load the Node environment variable
    iisreset
}

$existingValue = [System.Environment]::GetEnvironmentVariable($x64EnvironmentName, "Machine")
if ($existingValue -eq $x64InstallDirectory) {
    Write-Host "System environment variable '$x64EnvironmentName' is already set to '$x64InstallDirectory'. Skipping."
} else {
    [System.Environment]::SetEnvironmentVariable($x64EnvironmentName, $x64InstallDirectory, "Machine")
    Write-Host "System environment variable '$x64EnvironmentName' set to '$x64InstallDirectory'."

    # Reset IIS to load the Node environment variable
    iisreset
}


