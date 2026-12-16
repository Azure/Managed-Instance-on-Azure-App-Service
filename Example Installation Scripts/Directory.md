---
title: Directory of Example Installation Scripts for different scenarios
description: See examples of Installation Scripts which setup common dependencies.
author: anwestg
ms.topic: getting-started
ms.date: 02/12/2026
ms.author: anwestg
ms.reviewer:
---

# Example Installation Scripts

This directory contains a number of example Installation Scripts, each demonstrate how to setup key dependencies.  Examples inclide how to set up certain Windows Server Roles or Features, how to instal common third party components, install libraries to the Global Assembly Cache (GAC) and install Windows Services to support your applications.

## Examples

| Script Filename | Scenario |
|----------|------|
|[InstallDotnet.ps1](InstallDotnet.ps1)| Enables IIS features and uses `dotnet-install.ps1` to install the selected ASP.NET Core runtime (11.0.1 by default) privately to `C:\Dotnet\x86` and `C:\Dotnet\x64`. If `C:\Dotnet\x86\dotnet.exe` already exists, the script skips installation when both `Microsoft.NETCore.App` and `Microsoft.AspNetCore.App` match the exact version, and exits with an error otherwise. After a new install, it sets the machine variables `DOTNET_ROOT(x86)` and `DOTNET_ROOT` and resets IIS when either value changes. It does not install the .NET SDK or the ASP.NET Core Module for IIS. |
|[InstallJava.ps1](InstallJava.ps1)| Script which installs IIS and the HTTP Platform Handler, then installs a Java JDK or JRE to `C:\Java` from a zip or MSI package. Commented-out URLs cover Temurin, Corretto, OpenJDK, Microsoft, Zulu and Oracle builds. The script grants IIS read and execute access to the install folder when you use a zip package, sets `JAVA_HOME`, and resets IIS |
|[InstallNode.ps1](InstallNode.ps1)| Script which installs IIS, URL Rewrite and iisnode, then installs Node.js to `C:\Node`. The script sets `NODE_PATH` and resets IIS. Commented-out URLs are included for other Node.js versions |
|[InstallPhp.ps1](InstallPhp.ps1)| Script which installs IIS with CGI and the matching Visual C++ Redistributable, then extracts PHP to `C:\PHP` with the production `php.ini`. The script registers `php-cgi.exe` with FastCGI and adds a `*.php` handler. Commented-out URLs are included for PHP 7.4 and 5.6 |
|[InstallPython.ps1](InstallPython.ps1)| Script which installs IIS with CGI, then installs Python for all users to `C:\Python`. The script allows Python as a CGI processor, adds a `*.py` handler, sets `PYTHONHOME` and resets IIS |
|[InstallSMTP.ps1](InstallSMTP.ps1)| Script which installs the SMTP Service feature, management tools and supporting scripts.  This script also setups relay from localhost and sets port forwarding up for port 25 to 587 |
|[InstallSMTP_WithExternalRelay.ps1)](InstallSMTP_WithExternalRelay.ps1)| Script which installs the SMTP Service feature, management tools and supporting scripts.  Also takes in details of the Smart Host and Valid Domain Name.  The Smart Host could be a service such as Azure Communication Service or a third party provider and the domain name is the valid domain name for mail distribution.  Finally this script allso sets port forwarding for port 25 to 587 |
|[InstallMSMQ.ps1](InstallMSMQ.ps1)| Script which installs MSMQ Role and creates a queue ready to receive messages |
|[InstallComponent.ps1](InstallComponent.ps1)| Script which demonstrates how to run component installers such as Crystal Reports, Drivers, MSIs, Exes. |
|[InstallFont.ps1](InstallFont.ps1)| Script which installs provided font. |
|[InstallLanguagePack.ps1](InstallLanguagePack.ps1)| Script which shows how to install Language Packs for .NET Framework 4.8.1 on Windows Server 2022 |