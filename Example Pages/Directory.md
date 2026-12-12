---
title: Directory of Example Pages for different runtimes
description: See example diagnostic pages for ASP.NET, Node.js, PHP, and Python applications.
author: maya
ms.topic: getting-started
ms.date: 02/12/2026
ms.author: maya
ms.reviewer:
---

# Example Pages

This directory contains sample pages that report runtime and system information for applications hosted on Azure App Service. Use them as examples when validating an ASP.NET, Node.js, PHP, or Python deployment. These pages expose environment details, and some may display environment variable values. Restrict access before deploying them to a public application.

## Examples

| Filename | Scenario |
|----------|----------|
| [AspInfo.aspx](AspInfo.aspx) | ASP.NET diagnostic page showing Windows, .NET Framework, worker-process, and environment variable information. |
| [Node.web.config](Node.web.config) | IIS configuration that uses iisnode and URL Rewrite to route requests to the Node.js example page. IIS only applies this configuration if you rename the file to `web.config` in the deployed site. |
| [NodeInfo.js](NodeInfo.js) | Node.js diagnostic page showing runtime, operating system, CPU, and memory information. |
| [PhpInfo.php](PhpInfo.php) | PHP diagnostic page showing PHP runtime, effective settings, system details, and loaded extensions. |
| [PythonInfo.py](PythonInfo.py) | Python diagnostic page showing Python runtime, operating system, host, and web server information. |