<?php
date_default_timezone_set('UTC');

header('Content-Type: text/html; charset=UTF-8');
header('Cache-Control: no-store');
header("Content-Security-Policy: default-src 'none'; style-src 'unsafe-inline'; frame-ancestors 'none'; base-uri 'none'");

function escapeHtml($value)
{
    return htmlspecialchars((string) $value, ENT_QUOTES | ENT_SUBSTITUTE, 'UTF-8');
}

function setting($name)
{
    $value = ini_get($name);
    return $value === false ? 'Unavailable' : ($value === '' ? 'Not set' : $value);
}

function toggleSetting($name)
{
    $value = ini_get($name);
    if ($value === false) {
        return 'Unavailable';
    }
    return in_array(strtolower($value), array('1', 'on', 'true', 'yes'), true) ? 'On' : 'Off';
}

function renderDetails($details)
{
    foreach ($details as $label => $value) {
        echo '<div class="detail"><dt>', escapeHtml($label), '</dt><dd>', escapeHtml($value), '</dd></div>';
    }
}

$extensions = array_unique(array_merge(get_loaded_extensions(), get_loaded_extensions(true)));
natcasesort($extensions);
$system = array(
    'Operating system' => php_uname('s'),
    'OS release' => php_uname('r'),
    'OS build' => php_uname('v'),
    'Machine architecture' => php_uname('m'),
    'PHP process bitness' => (PHP_INT_SIZE * 8) . '-bit',
    'Server software' => isset($_SERVER['SERVER_SOFTWARE']) && $_SERVER['SERVER_SOFTWARE'] !== ''
        ? $_SERVER['SERVER_SOFTWARE'] : 'Not reported',
    'Server time (UTC)' => gmdate('Y-m-d H:i:s'),
);
$runtime = array(
    'PHP version' => PHP_VERSION,
    'Server API (SAPI)' => PHP_SAPI,
    'Zend Engine version' => zend_version(),
    'Thread safety' => PHP_ZTS ? 'Enabled' : 'Disabled',
    'Debug build' => PHP_DEBUG ? 'Yes' : 'No',
    'Configuration file' => php_ini_loaded_file() !== false ? 'Loaded' : 'Not loaded',
    'Default charset' => setting('default_charset'),
    'Effective timezone' => date_default_timezone_get(),
);
$settings = array(
    'Memory limit' => setting('memory_limit'),
    'Execution time limit (seconds)' => setting('max_execution_time'),
    'Input time limit (seconds)' => setting('max_input_time'),
    'Maximum input variables' => setting('max_input_vars'),
    'File uploads' => toggleSetting('file_uploads'),
    'Upload size limit' => setting('upload_max_filesize'),
    'POST size limit' => setting('post_max_size'),
    'Display errors' => setting('display_errors') === 'stderr' ? 'stderr' : toggleSetting('display_errors'),
    'Log errors' => toggleSetting('log_errors'),
    'OPcache for web requests' => toggleSetting('opcache.enable'),
);
?>
<!doctype html>
<html lang="en">
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>PHP System Information</title>
    <style>
        :root {
            color-scheme: light;
            --background: #f4f5e9;
            --surface: #fffff7;
            --line: #dce1c6;
            --text: #222d19;
            --muted: #526044;
            --accent: #3f5d1c;
            --gold: #faedb6;
            --mono: ui-monospace, Consolas, monospace;
            font-family: system-ui, 'Segoe UI', sans-serif;
        }
        * { box-sizing: border-box; }
        body {
            margin: 0; min-height: 100vh; color: var(--text); background: var(--background);
            background-image: radial-gradient(ellipse at 12% 0%, #e1ebbb 0, transparent 55%);
            line-height: 1.5;
        }
        .shell { max-width: 72rem; margin: auto; padding-inline: clamp(1rem, 4vw, 2.5rem); }
        .masthead { background: #2d401d; color: #fffff7; border-bottom: 1px solid #3f5d1c; }
        .masthead .shell { display: flex; align-items: center; justify-content: space-between; gap: .75rem; min-height: 4.25rem; }
        .brand { display: inline-flex; align-items: center; gap: .7rem; font-weight: 700; }
        .brand-icon { padding: .45rem .55rem; border-radius: .65rem; background: var(--gold); color: #4a390c; font: 700 .875rem/1.5 var(--mono); }
        .badge { padding: .2rem .65rem; border: 1px solid #dac878; border-radius: 999px; background: var(--gold); color: #4a390c; font-size: .75rem; font-weight: 650; white-space: nowrap; }
        main.shell { padding-block: clamp(1.5rem, 5vw, 3.5rem) 3rem; }
        .intro { margin-bottom: 1.5rem; }
        .eyebrow { margin: 0 0 .35rem; color: var(--accent); font-size: .75rem; font-weight: 700; letter-spacing: .16em; text-transform: uppercase; }
        h1 { margin: 0; font-size: clamp(1.65rem, 5vw, 3rem); line-height: 1.15; letter-spacing: -.035em; }
        h2 { display: flex; align-items: center; gap: .5rem; margin: 0 0 .75rem; font-size: 1.1rem; }
        .subtitle, .note { color: var(--muted); }
        .subtitle { margin: .65rem 0 0; }
        .note { margin: 0 0 .75rem; font-size: .875rem; }
        .grid { display: grid; grid-template-columns: repeat(2, minmax(0, 1fr)); gap: 1.25rem; }
        .panel { padding: clamp(1rem, 3vw, 1.5rem); background: var(--surface); border: 1px solid var(--line); border-radius: 1rem; box-shadow: 0 12px 30px #26331114; }
        dl { margin: 0; }
        .detail { display: grid; grid-template-columns: minmax(0, 2fr) minmax(0, 3fr); gap: .75rem; padding: .7rem 0; border-top: 1px solid var(--line); font-size: .875rem; }
        dt { color: var(--muted); }
        dd { margin: 0; }
        dd, .extensions { font: .875rem/1.5 var(--mono); overflow-wrap: anywhere; }
        .extensions { display: grid; grid-template-columns: repeat(auto-fit, minmax(min(100%, 8.5rem), 1fr)); gap: .4rem; margin: 0; padding: 0; list-style: none; }
        .extensions li { display: flex; justify-content: space-between; align-items: baseline; flex-wrap: wrap; column-gap: .5rem; padding: .35rem .55rem; border: 1px solid var(--line); border-radius: .5rem; background: #eef3de; color: var(--accent); }
        .extension-version { font-size: .75rem; color: var(--muted); }
        @media (max-width: 45rem) { .grid { grid-template-columns: minmax(0, 1fr); } }
    </style>
</head>
<body>
    <header class="masthead">
        <div class="shell">
            <span class="brand"><span class="brand-icon" aria-hidden="true">PHP</span> PHP Diagnostics</span>
            <span class="badge">Read only</span>
        </div>
    </header>
    <main class="shell">
        <div class="intro">
            <p class="eyebrow">Server diagnostics</p>
            <h1>PHP system information</h1>
            <p class="subtitle">Runtime, configuration, and host details reported by this PHP process.</p>
        </div>
        <div class="grid">
            <section class="panel">
                <h2>PHP runtime</h2>
                <dl><?php renderDetails($runtime); ?></dl>
            </section>
            <section class="panel">
                <h2>System</h2>
                <dl><?php renderDetails($system); ?></dl>
            </section>
            <section class="panel">
                <h2>PHP settings</h2>
                <p class="note">Effective settings for this request.</p>
                <dl><?php renderDetails($settings); ?></dl>
            </section>
            <section class="panel">
                <h2>Loaded extensions <span class="badge"><?= count($extensions) ?></span></h2>
                <p class="note">PHP and Zend extensions, with versions where reported.</p>
                <ul class="extensions" role="list">
                    <?php foreach ($extensions as $extension): ?>
                        <?php $version = phpversion($extension); ?>
                        <li>
                            <span><?= escapeHtml($extension) ?></span>
                            <?php if ($version !== false): ?>
                                <span class="extension-version"><?= escapeHtml($version) ?></span>
                            <?php endif; ?>
                        </li>
                    <?php endforeach; ?>
                </ul>
            </section>
        </div>
    </main>
</body>
</html>