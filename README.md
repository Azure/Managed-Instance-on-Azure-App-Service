# Managed Instance on Azure App Service

Managed Instance on Azure App Service is generally available for Windows web apps in select regions on Pv4 and Pmv4 plans. It doesn't support Linux or containers. See the [Managed Instance quickstart](https://learn.microsoft.com/azure/app-service/quickstart-managed-instance) for current regional availability and setup instructions.

## Repository resources

- [Frequently asked questions](FAQ.md): Worker configuration, preinstalled application stacks, installation script requirements, and plan operations.
- [Example configuration and installation scripts](Example%20Installation%20Scripts/Directory.md): Set up Windows features and application dependencies, including private x86 and x64 ASP.NET Core runtimes, Java, Node.js, PHP, and Python.
- [Example diagnostic pages](Example%20Pages/Directory.md): Inspect runtime and system information for ASP.NET Framework, ASP.NET Core, Node.js, PHP, and Python. The [ASP.NET Core diagnostics project](Example%20Pages/DotnetInfo/DotnetInfo.csproj) targets .NET 8 and .NET 10 and includes an IIS configuration. The [Node.js example](Example%20Pages/NodeInfo) also includes its own IIS configuration.
- [devShop sample application](DevShop/README.md): Deploy an ASP.NET Framework application on Managed Instance with Azure SQL and managed identity authentication.

> [!NOTE]
> Any script provided in this repository should be used as an example only. You are free to use the scripts, but must modify and validate them for your own scenario and use. Restrict access to deployed diagnostic pages because they can expose runtime and environment details.

For more information, see the [Managed Instance documentation](https://aka.ms/managedinstanceonappservicedocs).
