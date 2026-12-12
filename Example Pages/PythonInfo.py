import ctypes
import datetime
import os
import platform
import socket
import sys
from html import escape

try:
    import winreg
except ImportError:
    winreg = None


def read_windows_version():
    if winreg is None:
        return None
    key_path = r"SOFTWARE\Microsoft\Windows NT\CurrentVersion"
    values = {}
    with winreg.OpenKey(winreg.HKEY_LOCAL_MACHINE, key_path) as key:
        for name in ("ProductName", "DisplayVersion", "ReleaseId", "EditionID",
                     "CurrentBuild", "UBR", "InstallationType"):
            try:
                values[name] = winreg.QueryValueEx(key, name)[0]
            except OSError:
                pass

    build = str(values.get("CurrentBuild", platform.version().split(".")[-1]))
    product = values.get("ProductName", "Windows")
    # Windows 11 still reports "Windows 10" in ProductName.
    if product.startswith("Windows 10") and build.isdigit() and int(build) >= 22000:
        product = product.replace("Windows 10", "Windows 11", 1)

    ubr = values.get("UBR")
    full_build = "{}.{}".format(build, ubr) if ubr is not None else build
    return {
        "product": product,
        "display_version": values.get("DisplayVersion") or values.get("ReleaseId", "-"),
        "edition": values.get("EditionID", "-"),
        "installation_type": values.get("InstallationType", "-"),
        "build": full_build,
    }


class MemoryStatus(ctypes.Structure):
    _fields_ = [
        ("dwLength", ctypes.c_ulong),
        ("dwMemoryLoad", ctypes.c_ulong),
        ("ullTotalPhys", ctypes.c_ulonglong),
        ("ullAvailPhys", ctypes.c_ulonglong),
        ("ullTotalPageFile", ctypes.c_ulonglong),
        ("ullAvailPageFile", ctypes.c_ulonglong),
        ("ullTotalVirtual", ctypes.c_ulonglong),
        ("ullAvailVirtual", ctypes.c_ulonglong),
        ("ullAvailExtendedVirtual", ctypes.c_ulonglong),
    ]


def read_memory():
    if os.name != "nt":
        return None
    status = MemoryStatus()
    status.dwLength = ctypes.sizeof(MemoryStatus)
    if not ctypes.windll.kernel32.GlobalMemoryStatusEx(ctypes.byref(status)):
        return None
    return status.ullTotalPhys, status.ullAvailPhys, status.dwMemoryLoad


def read_uptime():
    if os.name != "nt":
        return None
    get_tick_count = ctypes.windll.kernel32.GetTickCount64
    get_tick_count.restype = ctypes.c_ulonglong
    return datetime.timedelta(milliseconds=get_tick_count())


def format_bytes(size):
    for unit in ("B", "KB", "MB", "GB", "TB"):
        if size < 1024 or unit == "TB":
            return "{:.1f} {}".format(size, unit)
        size /= 1024.0


def format_uptime(delta):
    total_minutes = int(delta.total_seconds() // 60)
    days, remainder = divmod(total_minutes, 60 * 24)
    hours, minutes = divmod(remainder, 60)
    return "{}d {}h {}m".format(days, hours, minutes)


def render_rows(rows):
    return "\n".join(
        '<div class="row"><span class="label">{}</span><span class="value">{}</span></div>'.format(
            escape(label), escape(str(value)))
        for label, value in rows
    )


def render_card(icon, title, rows):
    return """
        <section class="card">
            <h2><span class="icon">{}</span>{}</h2>
            {}
        </section>""".format(icon, escape(title), render_rows(rows))


windows = read_windows_version()
if windows:
    os_name = windows["product"]
    os_build = windows["build"]
    os_rows = [
        ("Product", windows["product"]),
        ("Version", windows["display_version"]),
        ("Build (with UBR)", windows["build"]),
        ("Edition", windows["edition"]),
        ("Installation type", windows["installation_type"]),
        ("Architecture", platform.machine()),
    ]
else:
    os_name = "{} {}".format(platform.system(), platform.release())
    os_build = platform.version()
    os_rows = [
        ("System", platform.system()),
        ("Release", platform.release()),
        ("Version", platform.version()),
        ("Architecture", platform.machine()),
    ]

host_rows = [
    ("Hostname", socket.gethostname()),
    ("Processor", platform.processor() or "-"),
    ("Logical CPUs", os.cpu_count() or "-"),
]
memory = read_memory()
if memory:
    total, available, load = memory
    host_rows += [
        ("Total memory", format_bytes(total)),
        ("Available memory", format_bytes(available)),
        ("Memory load", "{}%".format(load)),
    ]
uptime = read_uptime()
if uptime:
    host_rows.append(("Uptime", format_uptime(uptime)))

python_rows = [
    ("Version", platform.python_version()),
    ("Implementation", platform.python_implementation()),
    ("Compiler", platform.python_compiler()),
    ("Build", " ".join(platform.python_build())),
    ("Executable", sys.executable),
]

server_rows = [
    ("Server software", os.environ.get("SERVER_SOFTWARE", "-")),
    ("Server name", os.environ.get("SERVER_NAME", "-")),
    ("Gateway interface", os.environ.get("GATEWAY_INTERFACE", "-")),
    ("Process ID", os.getpid()),
    ("Server time", datetime.datetime.now().strftime("%Y-%m-%d %H:%M:%S")),
]

cards = "".join([
    render_card("&#128421;", "Operating System", os_rows),
    render_card("&#128013;", "Python", python_rows),
    render_card("&#9881;", "Hardware", host_rows),
    render_card("&#127760;", "Web Server", server_rows),
])

sys.stdout = open(sys.stdout.fileno(), "w", encoding="utf-8", closefd=False)
print("Content-Type: text/html; charset=utf-8")
print()
print("""<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>System Information</title>
<style>
    :root {{
        color-scheme: light;
        --ink: #302341;
        --muted: #5f506f;
        --accent: #613790;
        --line: #ded1ed;
    }}
    * {{ box-sizing: border-box; }}
    body {{
        margin: 0;
        min-height: 100vh;
        font-family: "Segoe UI", system-ui, -apple-system, sans-serif;
        background: linear-gradient(135deg, #faf6ff 0%, #e7daf9 100%);
        color: var(--ink);
        padding: 40px 20px;
    }}
    .container {{ max-width: 1100px; margin: 0 auto; }}
    header {{ text-align: center; margin-bottom: 36px; }}
    header h1 {{ margin: 0 0 8px; font-size: 2.2rem; font-weight: 600; color: #42225e; }}
    header p {{ margin: 0; color: var(--muted); }}
    .badges {{ margin-top: 18px; display: flex; gap: 10px; justify-content: center; flex-wrap: wrap; }}
    .badge {{
        background: #f0e5fc;
        border: 1px solid #d0b9ea;
        color: var(--accent);
        padding: 6px 14px;
        border-radius: 999px;
        font-size: 0.9rem;
    }}
    .grid {{
        display: grid;
        grid-template-columns: repeat(auto-fit, minmax(320px, 1fr));
        gap: 20px;
    }}
    .card {{
        background: rgba(255, 252, 255, 0.88);
        border: 1px solid var(--line);
        border-radius: 14px;
        padding: 22px 24px;
        box-shadow: 0 10px 30px rgba(55, 29, 82, 0.12);
        backdrop-filter: blur(6px);
    }}
    .card h2 {{
        margin: 0 0 14px;
        font-size: 1.15rem;
        font-weight: 600;
        color: var(--accent);
        display: flex;
        align-items: center;
        gap: 10px;
    }}
    .icon {{ font-size: 1.3rem; }}
    .row {{
        display: flex;
        justify-content: space-between;
        gap: 16px;
        padding: 9px 0;
        border-top: 1px solid var(--line);
    }}
    .label {{ color: var(--muted); white-space: nowrap; }}
    .value {{ text-align: right; word-break: break-all; font-family: Consolas, monospace; font-size: 0.92rem; }}
    footer {{ text-align: center; margin-top: 32px; color: var(--muted); font-size: 0.85rem; }}
</style>
</head>
<body>
<div class="container">
    <header>
        <h1>System Information</h1>
        <p>{hostname}</p>
        <div class="badges">
            <span class="badge">{os_name}</span>
            <span class="badge">Build {os_build}</span>
            <span class="badge">Python {python_version}</span>
        </div>
    </header>
    <div class="grid">{cards}
    </div>
    <footer>Generated {generated}</footer>
</div>
</body>
</html>""".format(
    hostname=escape(socket.gethostname()),
    os_name=escape(os_name),
    os_build=escape(os_build),
    python_version=escape(platform.python_version()),
    cards=cards,
    generated=escape(datetime.datetime.now().strftime("%Y-%m-%d %H:%M:%S")),
))
