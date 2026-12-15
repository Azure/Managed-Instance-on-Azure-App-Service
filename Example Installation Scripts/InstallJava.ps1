$ErrorActionPreference = "Stop"

### Specifies the Java installer
# Temurin JDK 25.0.5.1
$javaInstallerUrl = 'https://github.com/adoptium/temurin25-binaries/releases/download/jdk-25.0.5.1%2B2/OpenJDK25U-jdk_x64_windows_hotspot_25.0.5.1_2.zip'

# Temurin JRE 25.0.5.1
# $javaInstallerUrl = 'https://github.com/adoptium/temurin25-binaries/releases/download/jdk-25.0.5.1%2B2/OpenJDK25U-jre_x64_windows_hotspot_25.0.5.1_2.msi'

# Corretto 25.0.5.1.2
# $javaInstallerUrl = 'https://corretto.aws/downloads/resources/25.0.5.1.2/amazon-corretto-25.0.5.1.2-windows-x64-jdk.zip'

# Corretto 26.0.2.10.1
# $javaInstallerUrl = 'https://corretto.aws/downloads/resources/26.0.2.10.1/amazon-corretto-26.0.2.10.1-windows-x64-jdk.zip'

# Java OpenJDK 27.0.1.1
# $javaInstallerUrl = 'https://download.java.net/java/GA/jdk27.0.1.1/c3a705caf5044be8aa0b09e62be69b20/4/GPL/openjdk-27.0.1.1_windows-x64_bin.zip'

# Microsoft OpenJDK 25.0.5.1.1
# $javaInstallerUrl = 'https://aka.ms/download-jdk/microsoft-jdk-25.0.5.1-1-windows-x64.zip'

# Zulu 21.0.13.1.1
# $javaInstallerUrl = 'https://cdn.azul.com/zulu/bin/zulu21.54.203-ca-crac-jdk21.0.13.1.1-win_x64.zip'

# Zulu 17.0.21
# $javaInstallerUrl = 'https://cdn.azul.com/zulu/bin/zulu17.70.111-ca-jdk17.0.21-win_x64.msi'

# Oracle JDK 27.0.1.1
# $javaInstallerUrl = 'https://download.oracle.com/java/27/archive/jdk-27.0.1.1_windows-x64_bin.zip'

### Specifies the variables 
$workingDirectory = $env:Temp
$javaInstallerExtension = [IO.Path]::GetExtension(([uri]$javaInstallerUrl).AbsolutePath)
$javaInstaller = "$workingDirectory\JavaInstaller$javaInstallerExtension"
$javaInstallDirectory = "C:\Java"
$javaHomeEnvName = "JAVA_HOME"
$platformHandlerInstallerUrl = 'https://go.microsoft.com/fwlink/?LinkId=690721'
$platformHandlerInstaller = "$workingDirectory\HttpPlatformHandler.msi"
$uninstallRegistryPaths = @(
    'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*'
    'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*'
)

### Action
Set-Location $workingDirectory

# Configure IIS
Install-WindowsFeature Web-Server -IncludeManagementTools

# Download and install Http Platform Handler
$platformHandlerProductName = "HTTP Platform Handler"
$platformHandlerInstalled = Get-ItemProperty -Path $uninstallRegistryPaths | Where-Object { $_.DisplayName -like "*$platformHandlerProductName*" }

if ($platformHandlerInstalled) {
    Write-Host "Http Platform Handler is already installed. Skipping."
} else {
    Invoke-WebRequest -Uri $platformHandlerInstallerUrl -OutFile $platformHandlerInstaller
    
    Write-Host "Installing Http Platform Installer..."
    $result = Start-Process -FilePath "msiexec.exe" -ArgumentList "/i `"$platformHandlerInstaller`" /qn /norestart" -Wait -PassThru
    if ($result.ExitCode -eq 3010) {
        Write-Host "Reboot required during Http Platform Installer install"
        exit 3010
    }
    if ($result.ExitCode -ne 0) {
        Write-Error "Http Platform Installer installation failed with exit code $($result.ExitCode)."
        exit 1
    }
    
    $platformHandlerInstalled = Get-ItemProperty -Path $uninstallRegistryPaths | Where-Object { $_.DisplayName -like "*$platformHandlerProductName*" }
    if (-not $platformHandlerInstalled) {
        Write-Error "Http Platform Installer installation could not be verified."
        exit 1
    }
    
    Write-Host "Http Platform Installer installed successfully."
}

# Download and install Java
$javaBinPath = (Get-ChildItem $javaInstallDirectory\java.exe -Recurse -File -ErrorAction SilentlyContinue | Select-Object -First 1).FullName

if ($javaBinPath -and (Test-Path $javaBinPath)) {
    Write-Host "Java is already installed at '$javaInstallDirectory'. Skipping."
} else {
    Write-Host "Installing Java to '$javaInstallDirectory'..."

    Invoke-WebRequest -Uri $javaInstallerUrl -OutFile $javaInstaller

    if ($javaInstallerExtension -eq ".zip") {
        # Install using Zip
        # Clean up and prepare the parent
        if (Test-Path $javaInstallDirectory) {
            Remove-Item $javaInstallDirectory -Force -Recurse | Out-Null
        }
        if (-not (Test-Path (Split-Path $javaInstallDirectory))) {
            New-Item -ItemType Directory -Path (Split-Path $javaInstallDirectory) -Force | Out-Null
        }

        # Download and expand
        $tempDir = Join-Path $env:TEMP ([IO.Path]::GetRandomFileName())
        Write-Host "Using temporary folder $tempDir"
        New-Item -ItemType Directory -Path $tempDir | Out-Null
        Expand-Archive $javaInstaller -DestinationPath $tempDir

        # Move to javaInstallDirectory
        $javaFolder = (Get-Item $tempDir\*\bin\java.exe).Directory.Parent
        Move-Item $javaFolder.FullName $javaInstallDirectory
        Remove-Item $tempDir -Recurse -Force

        # Set Installed Folder Access
        $acl = Get-Acl -Path $javaInstallDirectory
        $inheritanceFlags = [System.Security.AccessControl.InheritanceFlags]::ContainerInherit -bor [System.Security.AccessControl.InheritanceFlags]::ObjectInherit
        $propagationFlags = [System.Security.AccessControl.PropagationFlags]::None
        $accessType = [System.Security.AccessControl.AccessControlType]::Allow

        $iisIdentities = @("IIS_IUSRS", "IUSR")

        foreach ($identity in $iisIdentities) {
            $accessRule = New-Object System.Security.AccessControl.FileSystemAccessRule(
                $identity,
                [System.Security.AccessControl.FileSystemRights]::ReadAndExecute,
                $inheritanceFlags,
                $propagationFlags,
                $accessType
            )
            $acl.SetAccessRule($accessRule)
        }

        Set-Acl -Path $javaInstallDirectory -AclObject $acl
        Write-Host "Granted IIS read/execute access to '$javaInstallDirectory'."
    } elseif ($javaInstallerExtension -eq ".msi") {
        # Install using Msi
        $result = Start-Process -FilePath "msiexec.exe" -ArgumentList "/i `"$javaInstaller`" /qn /norestart INSTALLDIR=`"$javaInstallDirectory`"" -Wait -PassThru
        if ($result.ExitCode -eq 3010) {
            Write-Host "Reboot required during Java Installer ($javaInstallerExtension) install"
            exit 3010
        }
        if ($result.ExitCode -ne 0) {
            Write-Error "Java installation failed with exit code $($result.ExitCode)."
            exit 1
        }
    } else {
        Write-Error "Java installer type ($javaInstallerExtension) not recognized"
        exit 1
    }

    $javaBinPath = (Get-ChildItem $javaInstallDirectory\java.exe -Recurse -File -ErrorAction SilentlyContinue | Select-Object -First 1).FullName
    if ((-not $javaBinPath) -or (-not (Test-Path $javaBinPath))) {
        Write-Error "Java installation could not be verified. '$javaBinPath' not found."
        exit 1
    }

    Write-Host "Java installed successfully."
}

# Set Environment Variable JAVA_HOME
$javaBinDirectory = Split-Path -LiteralPath $javaBinPath
if (-not $javaBinDirectory.EndsWith("\bin")) {
    Write-Error "Java.exe is not located in the 'bin' folder. Currently at $javaBinPath"
    exit 1
}
$javaHomeValue = Split-Path -LiteralPath $javaBinDirectory

$existingValue = [System.Environment]::GetEnvironmentVariable($javaHomeEnvName, "Machine")
if ($existingValue -eq $javaHomeValue) {
    Write-Host "System environment variable '$javaHomeEnvName' is already set to '$javaHomeValue'. Skipping."
} else {
    [System.Environment]::SetEnvironmentVariable($javaHomeEnvName, $javaHomeValue, "Machine")
    Write-Host "System environment variable '$javaHomeEnvName' set to '$javaHomeValue'."

    # Reset IIS to load the Node environment variable
    iisreset
}
