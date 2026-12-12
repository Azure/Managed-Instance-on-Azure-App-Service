$ErrorActionPreference = "Stop"

### Specifies the Python Installer, refering to https://www.python.org/downloads/windows/
# Python 3.14.11
$pythonInstallerUrl = 'https://www.python.org/ftp/python/3.14.11/python-3.14.11-amd64.exe'

# Python 3.6.0
# $pythonInstallerUrl = 'https://www.python.org/ftp/python/3.6.0/python-3.6.0-amd64.exe'

### Specifies the variables 
$workingDirectory = $env:TEMP
$pythonInstaller = "$workingDirectory\pythonInstall.exe"
$pythonInstallDirectory = "C:\Python"
$pythonExe = "$pythonInstallDirectory\python.exe"
$pythonEnvironmentVariable = "PYTHONHOME"
$pythonProcessor = "$pythonExe %s %s"
$appCmd = "$env:windir\System32\inetsrv\appcmd.exe"

### Action
Set-Location $workingDirectory

# Configure IIS
Install-WindowsFeature Web-Server, Web-CGI, Web-Mgmt-Console -IncludeManagementTools

# Download and install Python
if (Test-Path -LiteralPath $pythonExe) {
    Write-Host "Python is already installed at '$pythonInstallDirectory'. Skipping."
} else {
    Invoke-WebRequest -Uri $pythonInstallerUrl -OutFile $pythonInstaller
    Write-Host "Installing Python to '$pythonInstallDirectory'..."
    $result = Start-Process -FilePath $pythonInstaller -ArgumentList "/quiet /norestart InstallAllUsers=1 TargetDir=`"$pythonInstallDirectory`"" -Wait -PassThru
    if ($result.ExitCode -eq 3010) {
        Write-Host "Reboot required during Python install"
        exit 3010
    }
    if ($result.ExitCode -ne 0) {
        Write-Error "Python installation failed with exit code $($result.ExitCode)."
        exit 1
    }

    Write-Host "Python installed successfully."
}

# Configure IIS
& $appCmd set config /section:system.webServer/security/isapiCgiRestriction /+"[path='$pythonProcessor',allowed='True',description='Python CGI']" /commit:apphost
& $appCmd set config /section:system.webServer/handlers /+"[name='PythonCGI',path='*.py',verb='GET,HEAD',modules='CgiModule',scriptProcessor='$pythonProcessor',resourceType='File',requireAccess='Script']" /commit:apphost
& $appCmd set config /section:system.webServer/handlers /accessPolicy:"Read,Script" /commit:apphost

# Set Environment Variable PYTHONHOME
$existingValue = [System.Environment]::GetEnvironmentVariable($pythonEnvironmentVariable, "Machine")
if ($existingValue -eq $pythonInstallDirectory) {
    Write-Host "System environment variable '$pythonEnvironmentVariable' is already set to '$pythonInstallDirectory'. Skipping."
} else {
    [System.Environment]::SetEnvironmentVariable($pythonEnvironmentVariable, $pythonInstallDirectory, "Machine")
    Write-Host "System environment variable '$pythonEnvironmentVariable' set to '$pythonInstallDirectory'."

    # Reset IIS to load the Python environment variable
    iisreset
}