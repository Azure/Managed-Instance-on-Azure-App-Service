<%@ Page Language="C#" AutoEventWireup="true" EnableViewState="false" EnableSessionState="false" Async="false" %>
<%@ Import Namespace="System.Collections.Generic" %>
<%@ Import Namespace="System.ComponentModel" %>
<%@ Import Namespace="System.Diagnostics" %>
<%@ Import Namespace="System.IO" %>
<%@ Import Namespace="System.Security" %>
<%@ Import Namespace="System.Text.RegularExpressions" %>
<%@ Import Namespace="System.Threading.Tasks" %>

<script runat="server">
    protected class CommandResult
    {
        public string Arguments;
        public int? ExitCode;
        public string Output = string.Empty;
        public string Error = string.Empty;
        public string Failure;
        public bool Succeeded { get { return Failure == null && ExitCode == 0; } }
    }

    protected class InstalledItem
    {
        public string Name;
        public string Version;
        public string Location;
    }

    private const int CommandTimeoutMilliseconds = 20000;
    private static readonly Regex SdkLine = new Regex(@"^(?<version>\S+)\s+\[(?<path>.+)\]$");
    private static readonly Regex RuntimeLine = new Regex(@"^(?<name>\S+)\s+(?<version>\S+)\s+\[(?<path>.+)\]$");

    protected string DotnetPath;
    protected string DotnetLookup;
    protected CommandResult VersionResult;
    protected CommandResult SdksResult;
    protected CommandResult RuntimesResult;
    protected CommandResult InfoResult;
    protected readonly List<InstalledItem> Sdks = new List<InstalledItem>();
    protected readonly List<InstalledItem> Runtimes = new List<InstalledItem>();

    protected void Page_Load(object sender, EventArgs e)
    {
        Response.Cache.SetCacheability(HttpCacheability.NoCache);
        Response.Cache.SetNoStore();
        Response.AddHeader("Content-Security-Policy",
            "default-src 'none'; style-src 'unsafe-inline'; frame-ancestors 'none'; base-uri 'none'");

        DotnetPath = FindDotnet(out DotnetLookup);
        if (DotnetPath == null)
        {
            return;
        }

        VersionResult = RunDotnet("--version");
        SdksResult = RunDotnet("--list-sdks");
        RuntimesResult = RunDotnet("--list-runtimes");
        InfoResult = RunDotnet("--info");

        foreach (string line in SplitLines(SdksResult.Output))
        {
            var match = SdkLine.Match(line);
            if (match.Success)
            {
                Sdks.Add(new InstalledItem { Name = ".NET SDK", Version = match.Groups["version"].Value, Location = match.Groups["path"].Value });
            }
        }

        foreach (string line in SplitLines(RuntimesResult.Output))
        {
            var match = RuntimeLine.Match(line);
            if (match.Success)
            {
                Runtimes.Add(new InstalledItem { Name = match.Groups["name"].Value, Version = match.Groups["version"].Value, Location = match.Groups["path"].Value });
            }
        }
    }

    private static string FindDotnet(out string lookup)
    {
        var candidates = new List<KeyValuePair<string, string>>();

        foreach (string variable in new[] { "DOTNET_ROOT", "DOTNET_ROOT(x86)" })
        {
            var root = Environment.GetEnvironmentVariable(variable);
            if (!string.IsNullOrEmpty(root))
            {
                candidates.Add(new KeyValuePair<string, string>(variable + " environment variable", Path.Combine(root, "dotnet.exe")));
            }
        }

        var path = Environment.GetEnvironmentVariable("PATH") ?? string.Empty;
        foreach (string directory in path.Split(new[] { Path.PathSeparator }, StringSplitOptions.RemoveEmptyEntries))
        {
            try
            {
                candidates.Add(new KeyValuePair<string, string>("PATH", Path.Combine(directory.Trim().Trim('"'), "dotnet.exe")));
            }
            catch (ArgumentException) { }
        }

        foreach (Environment.SpecialFolder folder in new[] { Environment.SpecialFolder.ProgramFiles, Environment.SpecialFolder.ProgramFilesX86 })
        {
            var programFiles = Environment.GetFolderPath(folder);
            if (!string.IsNullOrEmpty(programFiles))
            {
                candidates.Add(new KeyValuePair<string, string>("Default install location", Path.Combine(programFiles, "dotnet", "dotnet.exe")));
            }
        }

        foreach (var candidate in candidates)
        {
            try
            {
                if (File.Exists(candidate.Value))
                {
                    lookup = candidate.Key;
                    return candidate.Value;
                }
            }
            catch (SecurityException) { }
            catch (UnauthorizedAccessException) { }
        }

        lookup = "Not found in DOTNET_ROOT, PATH, or the default install location";
        return null;
    }

    private CommandResult RunDotnet(string arguments)
    {
        var result = new CommandResult { Arguments = arguments };
        var startInfo = new ProcessStartInfo(DotnetPath, arguments)
        {
            UseShellExecute = false,
            CreateNoWindow = true,
            RedirectStandardOutput = true,
            RedirectStandardError = true,
            WorkingDirectory = Path.GetTempPath()
        };

        // Keep the CLI quiet and make sure it writes first-run state to a writable location.
        startInfo.EnvironmentVariables["DOTNET_NOLOGO"] = "1";
        startInfo.EnvironmentVariables["DOTNET_CLI_TELEMETRY_OPTOUT"] = "1";
        startInfo.EnvironmentVariables["DOTNET_SKIP_FIRST_TIME_EXPERIENCE"] = "1";
        startInfo.EnvironmentVariables["DOTNET_GENERATE_ASPNET_CERTIFICATE"] = "false";
        startInfo.EnvironmentVariables["DOTNET_ADD_GLOBAL_TOOLS_TO_PATH"] = "false";
        startInfo.EnvironmentVariables["DOTNET_CLI_HOME"] = Path.Combine(Path.GetTempPath(), "dotnet-cli-home");

        try
        {
            using (var process = Process.Start(startInfo))
            {
                Task<string> output = process.StandardOutput.ReadToEndAsync();
                Task<string> error = process.StandardError.ReadToEndAsync();

                if (!process.WaitForExit(CommandTimeoutMilliseconds))
                {
                    try { process.Kill(); } catch (InvalidOperationException) { } catch (Win32Exception) { }
                    result.Failure = "Timed out after " + (CommandTimeoutMilliseconds / 1000) + " seconds";
                    return result;
                }

                process.WaitForExit();
                result.ExitCode = process.ExitCode;
                result.Output = output.Result.Trim();
                result.Error = error.Result.Trim();
            }
        }
        catch (Win32Exception ex) { result.Failure = "Could not start dotnet.exe: " + ex.Message; }
        catch (InvalidOperationException ex) { result.Failure = "Could not start dotnet.exe: " + ex.Message; }
        catch (UnauthorizedAccessException ex) { result.Failure = "Could not start dotnet.exe: " + ex.Message; }

        return result;
    }

    private static IEnumerable<string> SplitLines(string text)
    {
        return (text ?? string.Empty).Split(new[] { "\r\n", "\n" }, StringSplitOptions.RemoveEmptyEntries);
    }

    protected static string DescribeResult(CommandResult result)
    {
        if (result == null) { return "Not run"; }
        if (result.Failure != null) { return result.Failure; }
        if (result.ExitCode == 0) { return "Exit code 0"; }
        return "Exit code " + result.ExitCode;
    }

    protected static string CommandText(CommandResult result)
    {
        if (result == null) { return string.Empty; }
        if (result.Failure != null) { return result.Failure; }
        var text = result.Output;
        if (!string.IsNullOrEmpty(result.Error))
        {
            text = string.IsNullOrEmpty(text) ? result.Error : text + Environment.NewLine + Environment.NewLine + result.Error;
        }
        return string.IsNullOrEmpty(text) ? "(no output)" : text;
    }

    protected string SdkVersion()
    {
        if (VersionResult != null && VersionResult.Succeeded && !string.IsNullOrEmpty(VersionResult.Output))
        {
            return VersionResult.Output;
        }
        return "No SDK resolved (runtime-only install or global.json mismatch)";
    }

    protected string HostVersion()
    {
        const string readError = "Could not read the file version";
        try
        {
            var version = FileVersionInfo.GetVersionInfo(DotnetPath).ProductVersion;
            if (string.IsNullOrEmpty(version)) { return "No version recorded"; }
            // ProductVersion looks like "8.0.11 @Commit: <sha>" or "8.0.11+<sha>"; keep only the version.
            var end = version.IndexOfAny(new[] { ' ', '+' });
            return end > 0 ? version.Substring(0, end) : version;
        }
        catch (FileNotFoundException) { return "File not found"; }
        catch (IOException) { return readError; }
        catch (UnauthorizedAccessException) { return readError; }
        catch (SecurityException) { return readError; }
    }
</script>

<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="utf-8" />
    <meta name="viewport" content="width=device-width, initial-scale=1" />
    <title>.NET Information</title>
    <style>
        :root {
            color-scheme: light;
            --background: #f5f2ec;
            --surface: #fffefa;
            --line: #e5dfd4;
            --text: #292d38;
            --muted: #62646c;
            --accent: #995c32;
            --mono: ui-monospace, Consolas, monospace;
            font-family: system-ui, 'Segoe UI', sans-serif;
        }
        * { box-sizing: border-box; }
        body {
            margin: 0; min-height: 100vh; color: var(--text); background: var(--background);
            background-image: radial-gradient(ellipse at 12% 0%, #f0dfc8 0, transparent 55%);
            line-height: 1.5;
        }
        .shell { max-width: 72rem; margin: auto; padding-inline: clamp(1rem, 4vw, 2.5rem); }
        .masthead { background: var(--surface); border-bottom: 1px solid var(--line); }
        .masthead .shell { display: flex; justify-content: space-between; align-items: center; gap: .75rem; min-height: 4.25rem; }
        .brand { display: inline-flex; align-items: center; gap: .7rem; font-weight: 700; }
        .brand-icon { flex: none; width: 2.25rem; height: 2.25rem; border-radius: .65rem; background: #f2e7d8; color: var(--accent); padding: .5rem; }
        .badge { padding: .2rem .65rem; border: 1px solid #dfc5a8; border-radius: 999px; background: #fbf3e8; color: #77441f; font-size: .75rem; white-space: nowrap; }
        main.shell { padding-block: clamp(1.5rem, 5vw, 3.5rem) 3rem; }
        .intro { margin-bottom: 1.5rem; }
        .eyebrow { margin: 0 0 .35rem; color: var(--accent); font-size: .75rem; font-weight: 700; letter-spacing: .16em; text-transform: uppercase; }
        h1 { margin: 0; font-size: clamp(1.65rem, 5vw, 3rem); line-height: 1.15; letter-spacing: -.035em; }
        h2 { margin: 0 0 .75rem; font-size: 1.1rem; }
        .subtitle { margin: .65rem 0 0; color: var(--muted); }
        .grid { display: grid; grid-template-columns: repeat(2, minmax(0, 1fr)); gap: 1.25rem; }
        .panel { padding: clamp(1rem, 3vw, 1.5rem); background: var(--surface); border: 1px solid var(--line); border-radius: 1rem; box-shadow: 0 12px 30px #0003; }
        .stack { margin-top: 1.25rem; }
        .note { margin: 0 0 .75rem; color: var(--muted); font-size: .875rem; }
        dl { margin: 0; }
        .detail { display: grid; grid-template-columns: minmax(0, 2fr) minmax(0, 3fr); gap: .75rem; padding: .7rem 0; border-top: 1px solid var(--line); font-size: .875rem; }
        dt { color: var(--muted); }
        dd { margin: 0; font: .875rem/1.5 var(--mono); overflow-wrap: anywhere; }
        table { width: 100%; border-collapse: collapse; font-size: .875rem; }
        th { text-align: left; color: var(--muted); font-weight: 600; padding: .5rem .5rem .5rem 0; }
        td { padding: .55rem .5rem .55rem 0; border-top: 1px solid var(--line); font-family: var(--mono); overflow-wrap: anywhere; }
        pre { margin: 0; padding: 1rem; max-height: 32rem; overflow: auto; background: #f7f3ec; border: 1px solid var(--line); border-radius: .6rem; font: .8rem/1.5 var(--mono); white-space: pre; }
        @media (max-width: 45rem) { .grid { grid-template-columns: minmax(0, 1fr); } }
    </style>
</head>
<body>
    <header class="masthead">
        <div class="shell">
            <span class="brand">
                <svg class="brand-icon" aria-hidden="true" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round">
                    <path d="M4 17V7l6 10V7m4 10V7h6m-6 5h4" />
                </svg>
                .NET Diagnostics
            </span>
            <span class="badge">Read only</span>
        </div>
    </header>
    <main class="shell">
        <div class="intro">
            <p class="eyebrow">Server diagnostics</p>
            <h1>.NET information</h1>
            <p class="subtitle">Installed .NET SDKs and runtimes reported by dotnet.exe on this instance.</p>
        </div>
<% if (DotnetPath == null) { %>
        <section class="panel">
            <h2>dotnet.exe not found</h2>
            <p class="note"><%: DotnetLookup %>. Install .NET or set DOTNET_ROOT, then reload this page.</p>
        </section>
<% } else { %>
        <div class="grid">
            <section class="panel">
                <h2>Host</h2>
                <dl>
                    <div class="detail"><dt>dotnet.exe path</dt><dd><%: DotnetPath %></dd></div>
                    <div class="detail"><dt>Found through</dt><dd><%: DotnetLookup %></dd></div>
                    <div class="detail"><dt>Host (muxer) version</dt><dd><%: HostVersion() %></dd></div>
                    <div class="detail"><dt>Active SDK (dotnet --version)</dt><dd><%: SdkVersion() %></dd></div>
                </dl>
            </section>
            <section class="panel">
                <h2>Summary</h2>
                <dl>
                    <div class="detail"><dt>Installed SDKs</dt><dd><%: Sdks.Count %></dd></div>
                    <div class="detail"><dt>Installed runtimes</dt><dd><%: Runtimes.Count %></dd></div>
                    <div class="detail"><dt>dotnet --list-sdks</dt><dd><%: DescribeResult(SdksResult) %></dd></div>
                    <div class="detail"><dt>dotnet --list-runtimes</dt><dd><%: DescribeResult(RuntimesResult) %></dd></div>
                    <div class="detail"><dt>dotnet --info</dt><dd><%: DescribeResult(InfoResult) %></dd></div>
                </dl>
            </section>
        </div>
        <section class="panel stack">
            <h2>Installed SDKs <span class="badge"><%: Sdks.Count %></span></h2>
<% if (Sdks.Count == 0) { %>
            <p class="note">No .NET SDKs were reported. <%: SdksResult.Succeeded ? string.Empty : CommandText(SdksResult) %></p>
<% } else { %>
            <table>
                <thead><tr><th>Version</th><th>Location</th></tr></thead>
                <tbody>
<% foreach (var sdk in Sdks) { %>
                    <tr><td><%: sdk.Version %></td><td><%: sdk.Location %></td></tr>
<% } %>
                </tbody>
            </table>
<% } %>
        </section>
        <section class="panel stack">
            <h2>Installed runtimes <span class="badge"><%: Runtimes.Count %></span></h2>
<% if (Runtimes.Count == 0) { %>
            <p class="note">No .NET runtimes were reported. <%: RuntimesResult.Succeeded ? string.Empty : CommandText(RuntimesResult) %></p>
<% } else { %>
            <table>
                <thead><tr><th>Runtime</th><th>Version</th><th>Location</th></tr></thead>
                <tbody>
<% foreach (var runtime in Runtimes) { %>
                    <tr><td><%: runtime.Name %></td><td><%: runtime.Version %></td><td><%: runtime.Location %></td></tr>
<% } %>
                </tbody>
            </table>
<% } %>
        </section>
        <section class="panel stack">
            <h2>dotnet --info</h2>
            <p class="note">Full output, including the host, environment, global.json, and RID details.</p>
            <pre><%: CommandText(InfoResult) %></pre>
        </section>
<% } %>
    </main>
</body>
</html>
