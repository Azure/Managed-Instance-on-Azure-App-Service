$ErrorActionPreference = "Stop"

### Specifies the PHP installer and its related VC redist
# Installer urls for PHP 8.5.12
$phpInstallerUrl = 'https://downloads.php.net/~windows/releases/archives/php-8.5.12-1-nts-Win32-vs17-x86.zip'
$vcredistUrl = 'https://aka.ms/vc14/vc_redist.x86.exe'

# Installer urls for PHP 7.4.33
# $phpInstallerUrl = 'https://downloads.php.net/~windows/releases/archives/php-7.4.33-nts-Win32-vc15-x86.zip'
# $vcredistUrl = 'https://aka.ms/vc14/vc_redist.x86.exe'

# Installer urls for PHP 5.6.40
# $phpInstallerUrl = 'https://downloads.php.net/~windows/releases/archives/php-5.6.40-nts-Win32-VC11-x86.zip'
# $vcredistUrl = 'https://download.microsoft.com/download/1/6/B/16B06F60-3B20-4FF2-B699-5E9B7962F9AE/VSU_4/vcredist_x86.exe'

### Specifies the variables 
$workingDirectory = $env:Temp
$vcredistInstaller = "$workingDirectory\vc_redist.exe"
$phpInstallerExtension = [System.IO.Path]::GetExtension(([uri]$phpInstallerUrl).AbsolutePath)
$phpRuntimeInstaller = "$workingDirectory\php_installer$phpInstallerExtension"
$phpRuntimeFolder = 'C:\PHP'
$phpCgiExe = "$phpRuntimeFolder\php-cgi.exe"
$appCmd = "$env:windir\System32\inetsrv\appcmd.exe"

### Action
Set-Location $workingDirectory

# Configure IIS
Install-WindowsFeature Web-Server, Web-CGI -IncludeManagementTools

# Download VCRedist installer and install
Invoke-WebRequest $vcredistUrl -OutFile $vcredistInstaller
$p = Start-Process -FilePath $vcredistInstaller -ArgumentList '/install /quiet /norestart' -Wait -PassThru
# Just print out for verification
$p 

# Download PHP Installer and install
Invoke-WebRequest $phpInstallerUrl -OutFile $phpRuntimeInstaller

if ($phpInstallerExtension -eq ".zip") {
    # For Zip installer, just expand
    New-Item -ItemType Directory -Path $phpRuntimeFolder -Force 
    Expand-Archive $phpRuntimeInstaller "$phpRuntimeFolder\"
    Copy-Item "$phpRuntimeFolder\php.ini-production" "$phpRuntimeFolder\php.ini"
} else {
    throw "$phpInstallerExtension not supported yet"
}

# Configure IIS to support PHP
& $appCmd set config /section:system.webServer/fastCgi "/+[fullPath='$phpCgiExe']"
& $appCmd set config /section:system.webServer/handlers "/+[name='PHP_FastCGI',path='*.php',verb='*',modules='FastCgiModule',scriptProcessor='$phpCgiExe',resourceType='Either']"
