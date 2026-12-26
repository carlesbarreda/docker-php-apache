#!/usr/bin/env sh

#set -eux
set -x

if [ ! -f "/var/www/html/index.php" ]; then
	cat <<'EOF' > "/var/www/html/index.php"
<?php
define('TEXT_DEFAULT_LDAP_NAME', 'Servidor LDAP');
define('TEXT_LDAP_ADMIN_DESCRIPTION', 'Administració del directori LDAP');
define('TEXT_PHP_INFO_DESCRIPTION', 'Configuració i mòduls de PHP');
define('TEXT_DEFAULT_SERVER', 'PHP Built-in');
define('TEXT_DASHBOARD', 'Dashboard');
define('TEXT_APPLICATIONS', 'Aplicacions');
define('TEXT_SERVICES_STATUS', 'Estat dels Serveis');
define('TEXT_ONLINE', 'ONLINE');
define('TEXT_OFFLINE', 'OFFLINE');
define('TEXT_NO_RESPONSE', 'Sense resposta');
define('TEXT_CONTAINER_RESOURCES', 'Recursos del Contenidor');
define('TEXT_CPU_LOAD', 'Càrrega CPU (1m / 5m / 15m)');
define('TEXT_MEMORY', 'Memòria RAM');
define('TEXT_MEMORY_IN_USE', '%s%% en ús');
define('TEXT_STORAGE', 'Emmagatzematge (/)');
define('TEXT_STORAGE_USED', '%s%% ocupat (%s lliures)');
define('TEXT_WEB_SERVER', 'Servidor Web');
define('TEXT_EXTENSIONS_LABEL', 'Extensions:');
define('TEXT_EXTENSIONS_LOADED', '%s carregades');
define('TEXT_PHP_EXTENSIONS', 'Extensions PHP (%s)');
define('TEXT_PHP_LDAP_REQUIREMENTS', 'Requisits clau per a phpLDAPadmin:');
define('TEXT_ALL_EXTENSIONS_LOADED', 'Totes les extensions carregades:');

// --- 1. COMPROVADOR DE PORTS (PING TCP) ---
function checkPort($host, $port, $timeout = 0.5) {
    $start = microtime(true);
    $fp = @fsockopen($host, $port, $errno, $errstr, $timeout);
    if ($fp) {
        fclose($fp);
        $ms = round((microtime(true) - $start) * 1000);
        return ['up' => true, 'ms' => $ms];
    }
    return ['up' => false, 'ms' => 0];
}

function parseServiceUrl($url, $defaultPort = 389) {
    if (strpos($url, '://') === false) {
        $url = 'tcp://' . $url;
    }
    $parts = parse_url($url);
    $host = $parts['host'] ?? '127.0.0.1';
    $port = $parts['port'] ?? (($parts['scheme'] ?? '') === 'ldaps' ? 636 : $defaultPort);
    return [$host, (int)$port];
}

$ldapUrl  = getenv('LDAP_HOST') ?: 'ldap://localhost:389';
$ldapName = getenv('LDAP_NAME') ?: TEXT_DEFAULT_LDAP_NAME;
list($ldapHost, $ldapPort) = parseServiceUrl($ldapUrl, (int)(getenv('LDAP_PORT') ?: 389));

$services = [
    ['name' => $ldapName, 'host' => $ldapHost, 'port' => $ldapPort],
];

if ($envChecks = getenv('SERVICE_CHECKS')) {
    $services = [];
    foreach (explode(',', $envChecks) as $item) {
        $p = array_map('trim', explode('|', $item));
        if (count($p) >= 3) {
            $services[] = ['name' => $p[0], 'host' => $p[1], 'port' => (int)$p[2]];
        }
    }
}

// --- 2. CONFIGURACIÓ D'ENLLAÇOS ---
$links = [
    ['name' => 'phpLDAPadmin', 'url' => '/pla1',   'desc' => TEXT_LDAP_ADMIN_DESCRIPTION, 'icon' => '👥'],
    ['name' => 'PHP Info',     'url' => '?info=1', 'desc' => TEXT_PHP_INFO_DESCRIPTION,   'icon' => '🐘'],
];
if ($envLinks = getenv('APP_LINKS')) {
    $links = [];
    foreach (explode(',', $envLinks) as $item) {
        $parts = array_map('trim', explode('|', $item));
        if (count($parts) >= 2) {
            $links[] = [
                'name' => $parts[0],
                'url'  => $parts[1],
                'desc' => $parts[2] ?? '',
                'icon' => $parts[3] ?? '🔗',
            ];
        }
    }
}

if (isset($_GET['info']) && $_GET['info'] === '1') {
    phpinfo();
    exit;
}

// --- 3. MÈTRIQUES DEL SISTEMA I EXTENSIONS PHP ---
$hostname = gethostname() ?: 'localhost';
$os       = php_uname('s') . ' ' . php_uname('r');
$phpVer   = PHP_VERSION;
$server   = $_SERVER['SERVER_SOFTWARE'] ?? TEXT_DEFAULT_SERVER;
$load     = function_exists('sys_getloadavg') ? sys_getloadavg() : [0, 0, 0];

$memTotal = 0; $memAvail = 0;
if (is_readable('/proc/meminfo')) {
    $meminfo = file_get_contents('/proc/meminfo');
    preg_match('/MemTotal:\s+(\d+)/', $meminfo, $mTotal);
    preg_match('/MemAvailable:\s+(\d+)/', $meminfo, $mAvail);
    $memTotal = isset($mTotal[1]) ? round($mTotal[1] / 1024) : 0;
    $memAvail = isset($mAvail[1]) ? round($mAvail[1] / 1024) : 0;
}
$memUsed = max(0, $memTotal - $memAvail);
$memPct  = $memTotal > 0 ? round(($memUsed / $memTotal) * 100) : 0;

$diskTotal = @disk_total_space('/') ?: 0;
$diskFree  = @disk_free_space('/') ?: 0;
$diskUsed  = max(0, $diskTotal - $diskFree);
$diskPct   = $diskTotal > 0 ? round(($diskUsed / $diskTotal) * 100) : 0;

// Extensions requerides / recomanades per a phpLDAPadmin
$requiredExts = ['ldap', 'session', 'pcre', 'xml', 'mbstring', 'openssl', 'gd'];
$loadedExts   = get_loaded_extensions();
sort($loadedExts, SORT_STRING | SORT_FLAG_CASE);

function formatBytes($bytes) {
    $units = ['B', 'KB', 'MB', 'GB', 'TB'];
    $i = $bytes > 0 ? floor(log($bytes, 1024)) : 0;
    return round($bytes / pow(1024, $i), 1) . ' ' . $units[$i];
}
?>
<!DOCTYPE html>
<html lang="ca">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title><?= htmlspecialchars($hostname) ?> — <?= TEXT_DASHBOARD ?></title>
    <style>
        :root {
            --bg: #0f172a; --card: #1e293b; --card-hover: #334155;
            --text: #f8fafc; --muted: #94a3b8; --accent: #38bdf8; --border: #334155;
            --up: #22c55e; --down: #ef4444;
        }
        * { box-sizing: border-box; margin: 0; padding: 0; }
        body {
            font-family: system-ui, -apple-system, sans-serif;
            background: var(--bg); color: var(--text);
            padding: 2rem; max-width: 1100px; margin: 0 auto;
        }
        /* header {
            display: flex; justify-content: space-between; align-items: center;
            border-bottom: 1px solid var(--border); padding-bottom: 1rem; margin-bottom: 2rem;
        } */
        header {
            justify-content: space-between; align-items: center;
            border-bottom: 1px solid var(--border); padding-bottom: 1rem; margin-bottom: 1rem;
        }
        header h1 { font-size: 1.5rem; font-weight: 600; }
        header span { color: var(--muted); font-size: 0.9rem; }
        h2 { font-size: 0.85rem; text-transform: uppercase; letter-spacing: 0.08em; color: var(--muted); margin-bottom: 1rem; }
        .grid {
            display: grid; grid-template-columns: repeat(auto-fill, minmax(240px, 1fr));
            gap: 1rem; margin-bottom: 2.5rem;
        }
        .card {
            background: var(--card); border: 1px solid var(--border); border-radius: 10px;
            padding: 1.2rem; text-decoration: none; color: inherit; transition: 0.15s;
        }
        a.card:hover { background: var(--card-hover); border-color: var(--accent); transform: translateY(-2px); }
        .card-header { display: flex; align-items: center; justify-content: space-between; margin-bottom: 0.4rem; }
        .card-title-group { display: flex; align-items: center; gap: 0.6rem; }
        .icon { font-size: 1.3rem; }
        .title { font-weight: 600; font-size: 1.05rem; }
        .desc { color: var(--muted); font-size: 0.85rem; line-height: 1.4; }
        .stat-val { font-size: 1.3rem; font-weight: 700; color: var(--accent); margin: 0.3rem 0; }
        .bar { height: 6px; background: #0f172a; border-radius: 3px; overflow: hidden; margin-top: 0.6rem; }
        .bar-fill { height: 100%; background: var(--accent); }
        .badge {
            display: inline-flex; align-items: center; gap: 0.35rem;
            font-size: 0.75rem; font-weight: 600; padding: 0.2rem 0.55rem; border-radius: 999px;
        }
        .badge-up { background: rgba(34, 197, 94, 0.15); color: var(--up); }
        .badge-down { background: rgba(239, 68, 68, 0.15); color: var(--down); }
        .dot { width: 7px; height: 7px; border-radius: 50%; background: currentColor; }
        .tag-list { display: flex; flex-wrap: wrap; gap: 0.45rem; margin-top: 0.75rem; }
        .tag {
            font-family: ui-monospace, monospace; font-size: 0.78rem;
            padding: 0.2rem 0.55rem; border-radius: 6px; background: #0f172a;
            border: 1px solid var(--border); color: var(--muted);
        }
        .tag-ok { border-color: rgba(34, 197, 94, 0.4); color: var(--up); background: rgba(34, 197, 94, 0.08); }
        .tag-miss { border-color: rgba(239, 68, 68, 0.4); color: var(--down); background: rgba(239, 68, 68, 0.08); }
    </style>
</head>
<body>
    <!-- <header>
        <h1>🖥️ <?= htmlspecialchars($hostname) ?></h1>
        <span><?= htmlspecialchars($os) ?> · PHP <?= htmlspecialchars($phpVer) ?></span>
    </header> -->
    <header>
        <div class="grid" style="margin-bottom: 0rem;">
            <div class="cardu">
                <div style="display: flex;"> 
                    <div style="display: flex; align-items: center; font-size: 1.5rem; font-weight: 600; margin-right: 0.5rem;">
                        🖥️
                    </div>
                    <div style="text-align: center;">
                        <h1 style="text-align: center;"><?= htmlspecialchars($hostname) ?></h1>
                        <div class="stat-val" style="font-size: 1rem; margin-top: 0.2rem;"><?= htmlspecialchars($os) ?></div>
                        <div class="stat-val" style="font-size: 1rem; margin-top: 0.2rem;">PHP <?= htmlspecialchars($phpVer) ?></div>
                        <div class="stat-val" style="font-size: 1rem; margin-top: 0.2rem;"><?= htmlspecialchars($server) ?></div>
                        <div class="desc"><?= TEXT_EXTENSIONS_LABEL ?> <?= sprintf(TEXT_EXTENSIONS_LOADED, count($loadedExts)) ?></div>
                    </div>
                </div>
            </div>

            <div class="card">
                <div class="desc"><?= TEXT_CPU_LOAD ?></div>
                <div class="stat-val"><?= number_format($load[0], 2) ?> · <?= number_format($load[1], 2) ?> · <?= number_format($load[2], 2) ?></div>
            </div>

            <div class="card">
                <div class="desc"><?= TEXT_MEMORY ?></div>
                <div class="stat-val"><?= $memUsed ?> / <?= $memTotal ?> MB</div>
                <div class="desc"><?= sprintf(TEXT_MEMORY_IN_USE, $memPct) ?></div>
                <div class="bar"><div class="bar-fill" style="width: <?= $memPct ?>%"></div></div>
            </div>

            <div class="card">
                <div class="desc"><?= TEXT_STORAGE ?></div>
                <div class="stat-val"><?= formatBytes($diskUsed) ?> / <?= formatBytes($diskTotal) ?></div>
                <div class="desc"><?= sprintf(TEXT_STORAGE_USED, $diskPct, formatBytes($diskFree)) ?></div>
                <div class="bar"><div class="bar-fill" style="width: <?= $diskPct ?>%"></div></div>
            </div>
        </div>
    </header>

    <h2><?= TEXT_APPLICATIONS ?></h2>
    <div class="grid">
        <?php foreach ($links as $app): ?>
            <a class="card" target="_blank" rel="noopener noreferrer" href="<?= htmlspecialchars($app['url']) ?>">
                <div class="card-header">
                    <div class="card-title-group">
                        <span class="icon"><?= $app['icon'] ?></span>
                        <span class="title"><?= htmlspecialchars($app['name']) ?></span>
                    </div>
                </div>
                <div class="desc"><?= htmlspecialchars($app['desc']) ?></div>
            </a>
        <?php endforeach; ?>
    </div>

    <h2><?= TEXT_SERVICES_STATUS ?></h2>
    <div class="grid">
        <?php foreach ($services as $srv): ?>
            <?php $status = checkPort($srv['host'], $srv['port']); ?>
            <div class="card">
                <div class="card-header">
                    <span class="title"><?= htmlspecialchars($srv['name']) ?></span>
                    <?php if ($status['up']): ?>
                        <span class="badge badge-up"><span class="dot"></span> <?= TEXT_ONLINE ?></span>
                    <?php else: ?>
                        <span class="badge badge-down"><span class="dot"></span> <?= TEXT_OFFLINE ?></span>
                    <?php endif; ?>
                </div>
                <div class="desc">
                    <?= htmlspecialchars($srv['host']) ?>:<?= $srv['port'] ?>
                    <?= $status['up'] ? " · {$status['ms']} ms" : ' · ' . TEXT_NO_RESPONSE ?>
                </div>
            </div>
        <?php endforeach; ?>
    </div>

    <!-- <h2><?= TEXT_CONTAINER_RESOURCES ?></h2>
    <div class="grid">
        <div class="card">
            <div class="desc"><?= TEXT_CPU_LOAD ?></div>
            <div class="stat-val"><?= number_format($load[0], 2) ?> · <?= number_format($load[1], 2) ?> · <?= number_format($load[2], 2) ?></div>
        </div>

        <div class="card">
            <div class="desc"><?= TEXT_MEMORY ?></div>
            <div class="stat-val"><?= $memUsed ?> / <?= $memTotal ?> MB</div>
            <div class="desc"><?= sprintf(TEXT_MEMORY_IN_USE, $memPct) ?></div>
            <div class="bar"><div class="bar-fill" style="width: <?= $memPct ?>%"></div></div>
        </div>

        <div class="card">
            <div class="desc"><?= TEXT_STORAGE ?></div>
            <div class="stat-val"><?= formatBytes($diskUsed) ?> / <?= formatBytes($diskTotal) ?></div>
            <div class="desc"><?= sprintf(TEXT_STORAGE_USED, $diskPct, formatBytes($diskFree)) ?></div>
            <div class="bar"><div class="bar-fill" style="width: <?= $diskPct ?>%"></div></div>
        </div>

        <div class="card">
            <div class="desc"><?= TEXT_WEB_SERVER ?></div>
            <div class="stat-val" style="font-size: 1rem; margin-top: 0.5rem;"><?= htmlspecialchars($server) ?></div>
            <div class="desc"><?= TEXT_EXTENSIONS_LABEL ?> <?= sprintf(TEXT_EXTENSIONS_LOADED, count($loadedExts)) ?></div>
        </div>
    </div> -->

    <h2><?= sprintf(TEXT_PHP_EXTENSIONS, count($loadedExts)) ?></h2>
    <div class="card" style="margin-bottom: 2.5rem;">
        <div class="desc"><?= TEXT_PHP_LDAP_REQUIREMENTS ?></div>
        <div class="tag-list" style="margin-bottom: 1.25rem;">
            <?php foreach ($requiredExts as $ext): ?>
                <?php $ok = extension_loaded($ext); ?>
                <span class="tag <?= $ok ? 'tag-ok' : 'tag-miss' ?>">
                    <?= $ok ? '✓' : '✗' ?> <?= htmlspecialchars($ext) ?>
                </span>
            <?php endforeach; ?>
        </div>

        <div class="desc"><?= TEXT_ALL_EXTENSIONS_LOADED ?></div>
        <div class="tag-list">
            <?php foreach ($loadedExts as $ext): ?>
                <span class="tag"><?= htmlspecialchars($ext) ?></span>
            <?php endforeach; ?>
        </div>
    </div>
</body>
</html>
EOF
	chown www-data:www-data "/var/www/html/index.php"
	chmod 644 "/var/www/html/index.php"
fi