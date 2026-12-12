$ErrorActionPreference = "Stop"

### Specifies the Node installer
# Node 26.14.0
$nodeInstallerUrl = 'https://nodejs.org/dist/v26.14.0/node-v26.14.0-x64.msi'

# Node 20.20.2
# $nodeInstallerUrl = 'https://nodejs.org/dist/v20.20.2/node-v20.20.2-x64.msi'

# Node 14.21.3
# $nodeInstallerUrl = 'https://nodejs.org/dist/v14.21.3/node-v14.21.3-x64.msi'

# Url Rewrite and IIS Node installers
$urlRewriteInstallerUrl = 'https://download.microsoft.com/download/1/2/8/128E2E22-C1B9-44A4-BE2A-5859ED1D4592/rewrite_amd64_en-US.msi'
$iisNodeInstallerUrl = 'https://github.com/Azure/iisnode/releases/download/v0.2.26/iisnode-full-v0.2.26-x64.msi'

### Specifies the variables 
$workingDirectory = $env:TEMP
$uninstallRegistryPaths = @(
    'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*'
    'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*'
)
$urlRewriteInstaller = "$workingDirectory\UrlRewrite.msi"
$iisNodeInstaller = "$workingDirectory\IisNode.msi"
$nodeInstaller = "$workingDirectory\node.msi"
$nodeInstallDirectory = "C:\Node"
$nodeBinPath = Join-Path $nodeInstallDirectory "node.exe"
$nodeEnvironmentVariable = "NODE_PATH"

### Action
Set-Location $workingDirectory

# Configure IIS
Install-WindowsFeature -Name Web-Server, Web-Scripting-Tools -IncludeManagementTools

# Download and install Url Rewrite
$urlRewriteProductName = "URL Rewrite Module"
$urlRewriteInstalled = Get-ItemProperty -Path $uninstallRegistryPaths | Where-Object { $_.DisplayName -like "*$urlRewriteProductName*" }

if ($urlRewriteInstalled) {
    Write-Host "UrlRewrite is already installed. Skipping."
} else {
    Invoke-WebRequest -Uri $urlRewriteInstallerUrl -OutFile $urlRewriteInstaller
    
    Write-Host "Installing UrlRewrite..."
    $result = Start-Process -FilePath "msiexec.exe" -ArgumentList "/i `"$urlRewriteInstaller`" /qn /norestart" -Wait -PassThru
    if ($result.ExitCode -eq 3010) {
        Write-Host "Reboot required during UrlRewrite install"
        exit 3010
    }
    if ($result.ExitCode -ne 0) {
        Write-Error "UrlRewrite installation failed with exit code $($result.ExitCode)."
        exit 1
    }
    
    $urlRewriteInstalled = Get-ItemProperty -Path $uninstallRegistryPaths | Where-Object { $_.DisplayName -like "*$urlRewriteProductName*" }
    if (-not $urlRewriteInstalled) {
        Write-Error "UrlRewrite installation could not be verified."
        exit 1
    }
    
    Write-Host "UrlRewrite installed successfully."
}

# Download and install IIS Node
$iisNodeProductName = "iisnode for iis"
$iisNodeInstalled = Get-ItemProperty -Path $uninstallRegistryPaths | Where-Object { $_.DisplayName -like "*$iisNodeProductName*" }

if ($iisNodeInstalled) {
    Write-Host "IisNode is already installed. Skipping."
} else {
    Invoke-WebRequest -Uri $iisNodeInstallerUrl -OutFile $iisNodeInstaller
    
    Write-Host "Installing IisNode..."
    $result = Start-Process -FilePath "msiexec.exe" -ArgumentList "/i `"$iisNodeInstaller`" /qn /norestart" -Wait -PassThru
    if ($result.ExitCode -eq 3010) {
        Write-Host "Reboot required during IisNode install"
        exit 3010
    }
    if ($result.ExitCode -ne 0) {
        Write-Error "IisNode installation failed with exit code $($result.ExitCode)."
        exit 1
    }

    $iisNodeInstalled = Get-ItemProperty -Path $uninstallRegistryPaths | Where-Object { $_.DisplayName -like "*$iisNodeProductName*" }
    if (-not $iisNodeInstalled) {
        Write-Error "IisNode installation could not be verified."
        exit 1
    }

    Write-Host "IisNode installed successfully."
}

# Install Node
if (Test-Path $nodeBinPath) {
    Write-Host "Node is already installed at '$nodeInstallDirectory'. Skipping."
} else {
    Invoke-WebRequest -Uri $nodeInstallerUrl -OutFile $nodeInstaller

    Write-Host "Installing Node to '$nodeInstallDirectory'..."

    $result = Start-Process -FilePath "msiexec.exe" -ArgumentList "/i `"$nodeInstaller`" /qn /norestart INSTALLDIR=`"$nodeInstallDirectory`"" -Wait -PassThru
    if ($result.ExitCode -eq 3010) {
        Write-Host "Reboot required during Node install"
        exit 3010
    }
    if ($result.ExitCode -ne 0) {
        Write-Error "Node installation failed with exit code $($result.ExitCode)."
        exit 1
    }

    Write-Host "Node installed successfully."
}

# Set Environment Variable NODE_PATH
$existingValue = [System.Environment]::GetEnvironmentVariable($nodeEnvironmentVariable, "Machine")
if ($existingValue -eq $nodeInstallDirectory) {
    Write-Host "System environment variable '$nodeEnvironmentVariable' is already set to '$nodeInstallDirectory'. Skipping."
} else {
    [System.Environment]::SetEnvironmentVariable($nodeEnvironmentVariable, $nodeInstallDirectory, "Machine")
    Write-Host "System environment variable '$nodeEnvironmentVariable' set to '$nodeInstallDirectory'."

    # Reset IIS to load the Node environment variable
    iisreset
}