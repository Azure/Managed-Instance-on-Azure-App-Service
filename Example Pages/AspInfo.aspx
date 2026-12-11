<%@ Page Language="C#" AutoEventWireup="true" EnableViewState="false" EnableSessionState="false" %>
<%@ Import Namespace="Microsoft.Win32" %>
<%@ Import Namespace="System.Collections.Generic" %>
<%@ Import Namespace="System.ComponentModel" %>
<%@ Import Namespace="System.Diagnostics" %>
<%@ Import Namespace="System.Globalization" %>
<%@ Import Namespace="System.IO" %>
<%@ Import Namespace="System.Runtime.InteropServices" %>
<%@ Import Namespace="System.Security" %>

<script runat="server">
    protected string RuntimeDirectory;
    protected readonly SortedSet<string> VariableNames = new SortedSet<string>(StringComparer.OrdinalIgnoreCase);

    protected void Page_Load(object sender, EventArgs e)
    {
        Response.Cache.SetCacheability(HttpCacheability.NoCache);
        Response.Cache.SetNoStore();
        Response.AddHeader("Content-Security-Policy",
            "default-src 'none'; style-src 'unsafe-inline'; frame-ancestors 'none'; base-uri 'none'");

        RuntimeDirectory = RuntimeEnvironment.GetRuntimeDirectory();
        foreach (string name in Environment.GetEnvironmentVariables().Keys)
        {
            VariableNames.Add(name);
        }
    }

    protected static string DisplayVariableValue(string name)
    {
        return Environment.GetEnvironmentVariable(name);
    }

    protected static string DescribeBits(bool is64Bit)
    {
        return is64Bit ? "64-bit" : "32-bit";
    }

    protected static string ReadFileVersion(string filePath)
    {
        const string readError = "Could not read the file version";
        try
        {
            var version = FileVersionInfo.GetVersionInfo(filePath).FileVersion;
            return string.IsNullOrEmpty(version) ? "No version recorded" : version;
        }
        catch (FileNotFoundException) { return "File not found"; }
        catch (IOException) { return readError; }
        catch (UnauthorizedAccessException) { return readError; }
        catch (SecurityException) { return readError; }
        catch (Win32Exception) { return readError; }
    }

    protected static string ReadFrameworkRelease()
    {
        const string readError = "Could not read the release key";
        var view = Environment.Is64BitOperatingSystem ? RegistryView.Registry64 : RegistryView.Default;
        try
        {
            using (var root = RegistryKey.OpenBaseKey(RegistryHive.LocalMachine, view))
            using (var key = root.OpenSubKey(@"SOFTWARE\Microsoft\NET Framework Setup\NDP\v4\Full"))
            {
                if (key != null)
                {
                    var release = key.GetValue("Release");
                    if (release is int)
                    {
                        return Convert.ToString(release, CultureInfo.InvariantCulture);
                    }
                }
            }
            return "Not recorded";
        }
        catch (SecurityException) { return readError; }
        catch (UnauthorizedAccessException) { return readError; }
        catch (IOException) { return readError; }
    }
</script>

<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="utf-8" />
    <meta name="viewport" content="width=device-width, initial-scale=1" />
    <title>ASP.NET System Information</title>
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
        .environment { margin-top: 1.25rem; }
        .environment h2 { margin-bottom: .35rem; }
        .note { margin: 0 0 .75rem; color: var(--muted); font-size: .875rem; }
        dl { margin: 0; }
        .detail { display: grid; grid-template-columns: minmax(0, 2fr) minmax(0, 3fr); gap: .75rem; padding: .7rem 0; border-top: 1px solid var(--line); font-size: .875rem; }
        dt { color: var(--muted); }
        dd { margin: 0; }
        dd, .environment dt { font: .875rem/1.5 var(--mono); overflow-wrap: anywhere; }
        @media (max-width: 45rem) { .grid { grid-template-columns: minmax(0, 1fr); } }
    </style>
</head>
<body>
    <header class="masthead">
        <div class="shell">
            <span class="brand">
                <svg class="brand-icon" aria-hidden="true" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round">
                    <rect x="3" y="4" width="18" height="13" rx="2" />
                    <path d="M8 21h8m-4-4v4M7 11h2l2-3 2 5 2-2h2" />
                </svg>
                ASP.NET Diagnostics
            </span>
            <span class="badge">Read only</span>
        </div>
    </header>
    <main class="shell">
        <div class="intro">
            <p class="eyebrow">Server diagnostics</p>
            <h1>System information</h1>
            <p class="subtitle">Windows and .NET Framework details from the ASP.NET worker process.</p>
        </div>
        <div class="grid">
            <section class="panel">
                <h2>System</h2>
                <dl>
                    <div class="detail"><dt>Operating system</dt><dd><%: Environment.OSVersion.VersionString %></dd></div>
                    <div class="detail"><dt>Windows KernelBase.dll</dt><dd><%: ReadFileVersion(Path.Combine(Environment.SystemDirectory, "KernelBase.dll")) %></dd></div>
                    <div class="detail"><dt>Operating system bitness</dt><dd><%: DescribeBits(Environment.Is64BitOperatingSystem) %></dd></div>
                    <div class="detail"><dt>Worker process bitness</dt><dd><%: DescribeBits(Environment.Is64BitProcess) %></dd></div>
                    <div class="detail"><dt>Logical processors available</dt><dd><%: Environment.ProcessorCount %></dd></div>
                </dl>
            </section>
            <section class="panel">
                <h2>.NET Framework</h2>
                <dl>
                    <div class="detail"><dt>Installed Framework release (DWORD)</dt><dd><%: ReadFrameworkRelease() %></dd></div>
                    <div class="detail"><dt>CLR runtime version</dt><dd><%: Environment.Version %></dd></div>
                    <div class="detail"><dt>Runtime directory</dt><dd><%: RuntimeDirectory %></dd></div>
                    <div class="detail"><dt>CLR file version</dt><dd><%: ReadFileVersion(Path.Combine(RuntimeDirectory, "clr.dll")) %></dd></div>
                    <div class="detail"><dt>Native Image Generator version</dt><dd><%: ReadFileVersion(Path.Combine(RuntimeDirectory, "ngen.exe")) %></dd></div>
                    <div class="detail"><dt>ASP.NET (System.Web.dll)</dt><dd><%: ReadFileVersion(typeof(System.Web.HttpRuntime).Assembly.Location) %></dd></div>
                </dl>
            </section>
        </div>
        <section class="panel environment">
            <h2>Environment variables <span class="badge"><%: VariableNames.Count %></span></h2>
<% if (VariableNames.Count == 0) { %>
            <p class="note">No environment variables are set.</p>
<% } else { %>
            <dl>
<% foreach (string name in VariableNames) { %>
                <div class="detail"><dt><%: name %></dt><dd><%: DisplayVariableValue(name) %></dd></div>
<% } %>
            </dl>
<% } %>
        </section>
    </main>
</body>
</html>
