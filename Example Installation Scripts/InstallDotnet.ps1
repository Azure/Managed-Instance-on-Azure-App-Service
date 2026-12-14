$ErrorActionPreference = "Stop"

### Specifies the Dotnet installer
# Dotnet 11.0.1
$dotnetInstallerUrl = 'https://builds.dotnet.microsoft.com/dotnet/aspnetcore/Runtime/11.0.1/dotnet-hosting-11.0.1-win.exe'
$dotnetVersion = "11.0.1"

# Dotnet 10.0.16
# $dotnetInstallerUrl = 'https://builds.dotnet.microsoft.com/dotnet/aspnetcore/Runtime/10.0.16/dotnet-hosting-10.0.16-win.exe'
# $dotnetVersion = "10.0.16"

# Dotnet 8.0.34
# $dotnetInstallerUrl = 'https://builds.dotnet.microsoft.com/dotnet/aspnetcore/Runtime/8.0.34/dotnet-hosting-8.0.34-win.exe'
# $dotnetVersion = "8.0.34"

### Specifies the variables 
$workingDirectory = $env:Temp
$dotnetInstaller = "$workingDirectory\dotnetInstaller.exe"

### Action
Set-Location $workingDirectory

# Configure IIS
Install-WindowsFeature -Name Web-Server, Web-Default-Doc, Web-Static-Content, Web-Http-Errors, Web-Http-Logging, Web-Request-Monitor, Web-Filtering, Web-Mgmt-Console -IncludeManagementTools

# Install Dotnet
$dotnetExecutable = Join-Path $env:ProgramFiles 'dotnet\dotnet.exe'
$hasExactRuntimes = $false

if (Test-Path -LiteralPath $dotnetExecutable -PathType Leaf) {
    # dotnet Executable exists, check binary and version correctness
    $runtimes = @(& $dotnetExecutable --list-runtimes)
    if ($LASTEXITCODE -ne 0) {
        throw "dotnet --list-runtimes failed with exit code $LASTEXITCODE."
    }

    $escapedVersion = [regex]::Escape($dotnetVersion)
    $hasExactRuntimes =
        ($runtimes -match "^Microsoft\.NETCore\.App\s+$escapedVersion\s+\[").Count -gt 0 -and
        ($runtimes -match "^Microsoft\.AspNetCore\.App\s+$escapedVersion\s+\[").Count -gt 0
    
    if (-not $hasExactRuntimes) {
        throw "Different runtime version exists"
    }
} else {
    # Download
    Invoke-WebRequest -Uri $dotnetInstallerUrl -OutFile $dotnetInstaller

    # Install
    Write-Host "Installing dotnet $dotnetVersion Installer..."
    $result = Start-Process -FilePath $dotnetInstaller -ArgumentList '/install', '/quiet', '/norestart' -Wait -PassThru
    if ($result.ExitCode -eq 3010) {
        Write-Host "Reboot required during dontnet install"
        exit 3010
    }
    if ($result.ExitCode -ne 0) {
        Write-Error "Dotnet installation failed with exit code $($result.ExitCode)."
        exit 1
    }
    Write-Host "Dotnet installed successfully."

    # IIS Reset
    iisreset
}