---
title: Directory of Example Pages for different runtimes
description: See example diagnostic pages for ASP.NET, .NET, Node.js, PHP, and Python applications.
author: maya
ms.topic: getting-started
ms.date: 02/12/2026
ms.author: maya
ms.reviewer:
---

# Example Pages

This directory contains sample pages that report runtime and system information for applications hosted on Azure App Service. Use them as examples when validating an ASP.NET, .NET, Node.js, PHP, or Python deployment. These pages expose environment details; `AspInfo.aspx` also displays environment variable values. Restrict access before deploying diagnostic pages to a public application.

## Examples

| Filename | Scenario |
|----------|----------|
| [AspInfo.aspx](AspInfo.aspx) | ASP.NET diagnostic page showing Windows, .NET Framework, worker-process, and environment variable information. |
| [DotnetInfo.aspx](DotnetInfo.aspx) | ASP.NET page that locates and runs `dotnet.exe` to show its host version, active SDK, installed SDKs and runtimes, and full `dotnet --info` output. Commands have a 20-second timeout; the page does not install or modify .NET. |
| [DotnetInfo.csproj](DotnetInfo/DotnetInfo.csproj) | ASP.NET Core diagnostics project targeting .NET 8 and .NET 10. [DotnetInfo.cs](DotnetInfo/DotnetInfo.cs) reports the host, SDKs, and runtimes and checks architecture-specific .NET roots, including `DOTNET_ROOT(x86)` on 32-bit Windows. The project includes an IIS [web.config](DotnetInfo/web.config). |
| [NodeInfo.js](NodeInfo/NodeInfo.js) | Node.js diagnostic page showing runtime, operating system (including the Windows build and update revision), CPU, and memory information. |
| [Node.js web.config](NodeInfo/web.config) | Uses iisnode and URL Rewrite to route requests to `NodeInfo.js` and launches Node.js from `%NODE_PATH%`. Deploy both files together at the site root with the configuration named `web.config`. The configuration is designed for workers configured with [InstallNode.ps1](../Example%20Installation%20Scripts/InstallNode.ps1). |
| [PhpInfo.php](PhpInfo.php) | PHP diagnostic page showing PHP runtime, effective settings, system details, and loaded extensions. |
| [PythonInfo.py](PythonInfo.py) | Python diagnostic page showing Python runtime, operating system, host, and web server information. |

## Run and deploy the ASP.NET Core diagnostics page

From this directory, use the .NET 11 SDK or later and choose a target framework explicitly. These commands target .NET 10; substitute `net8.0` to target .NET 8.

```powershell
dotnet run --project .\DotnetInfo\DotnetInfo.csproj --framework net10.0
dotnet publish .\DotnetInfo\DotnetInfo.csproj --configuration Release --framework net10.0 --self-contained false --output .\publish
```

For a local run, open the URL shown in the console. For IIS, deploy the contents of `publish`, not the source file. The supplied `web.config` uses in-process hosting and points to `%DOTNET_ROOT%\dotnet.exe` and `DotnetInfo.dll`. With the defaults from [InstallDotnet.ps1](../Example%20Installation%20Scripts/InstallDotnet.ps1), that host path points to the x64 installation. Make sure the runtime matches the published target framework and the IIS app pool architecture. For a 32-bit app pool, update `processPath` to point to the x86 host.

IIS also needs `AspNetCoreModuleV2`. The private runtime installer does not install this module or the SDK; the SDK is needed to build and publish, not to host the published app.