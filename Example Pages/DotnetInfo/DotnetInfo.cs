#nullable enable

using System;
using System.ComponentModel;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Net;
using System.Runtime.InteropServices;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading;
using System.Threading.Tasks;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.Extensions.Logging;

var app = WebApplication.CreateBuilder(args).Build();
app.MapGet("/", ShowDotnetInfoAsync);
app.Run();

static async Task<IResult> ShowDotnetInfoAsync(HttpContext context, ILoggerFactory loggerFactory, CancellationToken cancellationToken)
{
    context.Response.Headers.CacheControl = "no-store";
    context.Response.Headers.ContentSecurityPolicy = "default-src 'none'; style-src 'unsafe-inline'; frame-ancestors 'none'; base-uri 'none'";

    var logger = loggerFactory.CreateLogger("DotnetInfo");
    var dotnet = FindDotnet();
    if (dotnet is not { } host)
    {
        logger.LogWarning("No dotnet executable was found for the diagnostics page.");
        return Html("""
            <section><h2>.NET host not found</h2>
            <p>Install .NET or set the appropriate DOTNET_ROOT environment variable, then reload this page.</p></section>
            """, StatusCodes.Status503ServiceUnavailable);
    }

    var results = await Task.WhenAll(new[] { "--version", "--list-sdks", "--list-runtimes", "--info" }
        .Select(command => RunDotnetAsync(host.Path, command, logger, cancellationToken)));
    var version = results[0];
    var sdks = results[1];
    var runtimes = results[2];
    var info = results[3];

    return Html($"""
        <section>
          <h2>Host</h2>
          <dl>
            <dt>Executable path</dt><dd>{Encode(host.Path)}</dd>
            <dt>Found through</dt><dd>{Encode(host.Source)}</dd>
            <dt>Executable version</dt><dd>{Encode(FileVersionInfo.GetVersionInfo(host.Path).ProductVersion?.Split(new[] { ' ', '+' })[0] ?? "Not recorded")}</dd>
            <dt>Active SDK</dt><dd>{Encode(version.ExitCode == 0 ? version.Output : version.Status)}</dd>
          </dl>
          {(version.ExitCode != 0 && (version.Output.Length > 0 || version.Error.Length > 0)
              ? $"<pre>{Encode(DescribeOutput(version))}</pre>"
              : "")}
        </section>
        <section>
          <h2>Command status</h2>
          <ul>{string.Concat(results.Select(result => $"<li><code>{result.Command}</code>: {Encode(result.Status)}</li>"))}</ul>
        </section>
        {Inventory("Installed SDKs", sdks, @"^(\S+)\s+\[(.+)\]$", "Version", "Location")}
        {Inventory("Installed runtimes", runtimes, @"^(\S+)\s+(\S+)\s+\[(.+)\]$", "Runtime", "Version", "Location")}
        <section><h2>dotnet --info</h2><pre>{Encode(DescribeOutput(info))}</pre></section>
        """);
}

static (string Path, string Source)? FindDotnet()
{
    var executable = OperatingSystem.IsWindows() ? "dotnet.exe" : "dotnet";
    var architecture = RuntimeInformation.ProcessArchitecture;
    var roots = architecture == Architecture.X86 && OperatingSystem.IsWindows()
        ? new[] { "DOTNET_ROOT_X86", "DOTNET_ROOT(x86)", "DOTNET_ROOT" }
        : new[] { $"DOTNET_ROOT_{architecture.ToString().ToUpperInvariant()}", "DOTNET_ROOT" };

    foreach (var variable in roots)
    {
        if (Environment.GetEnvironmentVariable(variable) is { } root &&
            FindInDirectory(root, executable) is { } path)
        {
            return (path, variable);
        }
    }

    if (Environment.ProcessPath is { } processPath &&
        string.Equals(Path.GetFileName(processPath), executable, StringComparison.OrdinalIgnoreCase))
    {
        return (processPath, "Running .NET host");
    }

    foreach (var directory in (Environment.GetEnvironmentVariable("PATH") ?? "").Split(Path.PathSeparator))
    {
        if (FindInDirectory(directory.Trim().Trim('"'), executable) is { } path)
            return (path, "PATH");
    }

    foreach (var folder in new[] { Environment.SpecialFolder.ProgramFiles, Environment.SpecialFolder.ProgramFilesX86 })
    {
        if (FindInDirectory(Path.Combine(Environment.GetFolderPath(folder), "dotnet"), executable) is { } path)
            return (path, "Default install location");
    }

    return null;
}

static string? FindInDirectory(string directory, string executable)
{
    if (!Path.IsPathFullyQualified(directory))
        return null;

    var path = Path.Combine(directory, executable);
    return File.Exists(path) ? path : null;
}

static async Task<CommandResult> RunDotnetAsync(string path, string command, ILogger logger, CancellationToken cancellationToken)
{
    using var timeout = CancellationTokenSource.CreateLinkedTokenSource(cancellationToken);
    timeout.CancelAfter(TimeSpan.FromSeconds(20));
    var startInfo = new ProcessStartInfo(path)
    {
        UseShellExecute = false,
        CreateNoWindow = true,
        RedirectStandardOutput = true,
        RedirectStandardError = true,
        WorkingDirectory = Path.GetTempPath()
    };
    startInfo.ArgumentList.Add(command);
    startInfo.Environment["DOTNET_NOLOGO"] = "1";
    startInfo.Environment["DOTNET_CLI_TELEMETRY_OPTOUT"] = "1";
    startInfo.Environment["DOTNET_GENERATE_ASPNET_CERTIFICATE"] = "false";
    startInfo.Environment["DOTNET_ADD_GLOBAL_TOOLS_TO_PATH"] = "false";
    startInfo.Environment["DOTNET_CLI_HOME"] = Path.Combine(Path.GetTempPath(), "dotnet-cli-home");

    using var process = new Process { StartInfo = startInfo };
    try
    {
        if (!process.Start())
            throw new InvalidOperationException("The .NET host process did not start.");
    }
    catch (Exception ex) when (ex is Win32Exception or InvalidOperationException)
    {
        logger.LogWarning(ex, "Could not start dotnet {Command}.", command);
        return new(command, null, "", "", "Could not start the .NET host");
    }

    try
    {
        var output = process.StandardOutput.ReadToEndAsync(timeout.Token);
        var error = process.StandardError.ReadToEndAsync(timeout.Token);
        await Task.WhenAll(output, error, process.WaitForExitAsync(timeout.Token));

        return new(command, process.ExitCode, (await output).Trim(), (await error).Trim(), $"Exit code {process.ExitCode}");
    }
    catch (OperationCanceledException) when (timeout.IsCancellationRequested)
    {
        try
        {
            if (!process.HasExited)
                process.Kill(entireProcessTree: true);
        }
        catch (InvalidOperationException) when (process.HasExited)
        {
            // The process exited before it could be stopped.
        }
        catch (Win32Exception ex)
        {
            logger.LogWarning(ex, "Could not stop dotnet {Command}.", command);
        }

        cancellationToken.ThrowIfCancellationRequested();
        logger.LogWarning("dotnet {Command} timed out.", command);
        return new(command, null, "", "", "Timed out after 20 seconds");
    }
}

static string Inventory(string title, CommandResult result, string pattern, params string[] headings)
{
    var html = new StringBuilder($"<section><h2>{title}</h2>");
    if (result.ExitCode != 0)
        return html.Append($"<p>{Encode(result.Status)}</p><pre>{Encode(DescribeOutput(result))}</pre></section>").ToString();

    var rows = result.Output.Split('\n', StringSplitOptions.RemoveEmptyEntries)
        .Select(line => Regex.Match(line.Trim(), pattern)).ToArray();
    if (rows.Length == 0)
        return html.Append("<p>None reported.</p></section>").ToString();
    if (rows.Any(row => !row.Success))
        return html.Append($"<pre>{Encode(result.Output)}</pre></section>").ToString();

    html.Append("<table><thead><tr>");
    foreach (var heading in headings)
        html.Append($"<th scope=\"col\">{heading}</th>");
    html.Append("</tr></thead><tbody>");
    foreach (var row in rows)
    {
        html.Append("<tr>");
        for (var column = 1; column < row.Groups.Count; column++)
            html.Append($"<td>{Encode(row.Groups[column].Value)}</td>");
        html.Append("</tr>");
    }
    return html.Append("</tbody></table></section>").ToString();
}

static string DescribeOutput(CommandResult result) =>
    string.Join(Environment.NewLine, new[] { result.Output, result.Error }.Where(text => text.Length > 0)) is { Length: > 0 } output
        ? output
        : "(no output)";

static string Encode(string value) => WebUtility.HtmlEncode(value);

static IResult Html(string content, int statusCode = StatusCodes.Status200OK) => TypedResults.Content($$"""
    <!doctype html>
    <html lang="en">
    <head>
      <meta charset="utf-8">
      <meta name="viewport" content="width=device-width, initial-scale=1">
      <title>.NET Information</title>
      <style>
        body { max-width: 72rem; margin: auto; padding: 1.5rem; background: #f5f2ec; color: #292d38; font: 1rem/1.5 system-ui, sans-serif; }
        section { margin: 1rem 0; padding: 1rem 1.5rem; border: 1px solid #e5dfd4; border-radius: 1rem; background: #fffefa; }
        h2 { margin-top: 0; }
        dd, td, pre { font-family: Consolas, monospace; overflow-wrap: anywhere; }
        table { width: 100%; border-collapse: collapse; }
        th, td { padding: .5rem; border-bottom: 1px solid #e5dfd4; text-align: left; }
        pre { overflow: auto; max-height: 32rem; }
      </style>
    </head>
    <body>
      <main>
        <h1>.NET Information</h1>
        <p>Installed .NET SDKs and runtimes reported by the selected .NET host.</p>
        {{content}}
      </main>
    </body>
    </html>
    """, "text/html; charset=utf-8", statusCode: statusCode);

internal sealed record CommandResult(string Command, int? ExitCode, string Output, string Error, string Status);