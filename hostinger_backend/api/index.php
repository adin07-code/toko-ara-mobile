<?php
declare(strict_types=1);

/**
 * TokoAra — Backend API Hardened untuk Hostinger (https://adinnugraha.site/toko-ara/api/)
 * Fitur keamanan: API Key constant-time check, Security Headers, Per-IP Rate Limiter (60/mnt),
 * Payload size limit (10MB), dan Rolling Auto-Backup 5 versi terakhir anti-hilang.
 */

header('Content-Type: application/json; charset=utf-8');
header('X-Content-Type-Options: nosniff');
header('X-Frame-Options: DENY');
header('Referrer-Policy: no-referrer');
header('Cache-Control: no-store, no-cache, must-revalidate');

$configPath = __DIR__ . '/config.php';
$config = file_exists($configPath)
    ? require $configPath
    : require __DIR__ . '/config.example.php';

// Strict CORS Headers
$origin = $_SERVER['HTTP_ORIGIN'] ?? '';
$allowedOrigins = $config['allowed_origins'] ?? [
    'https://adinnugraha.site',
    'https://www.adinnugraha.site',
    'https://toko.adinnugraha.site',
];
if ($origin && in_array($origin, $allowedOrigins, true)) {
    header("Access-Control-Allow-Origin: {$origin}");
    header('Vary: Origin');
} elseif ($origin === '') {
    header('Access-Control-Allow-Origin: *');
}
header('Access-Control-Allow-Methods: GET, POST, OPTIONS');
header('Access-Control-Allow-Headers: Content-Type, Accept, X-API-Key');

if (($_SERVER['REQUEST_METHOD'] ?? 'GET') === 'OPTIONS') {
    http_response_code(204);
    exit;
}

function respond(array $data, int $status = 200): void
{
    http_response_code($status);
    echo json_encode($data, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES);
    exit;
}

$storageDir = __DIR__ . '/storage';
$backupDir = $storageDir . '/backups';
$rateDir = $storageDir . '/ratelimit';
$storageFile = $storageDir . '/toko_ara_snapshot.json';

if (!is_dir($storageDir)) {
    @mkdir($storageDir, 0750, true);
}

// Per-IP Rate Limiter (maks 60 request / 60 detik)
$clientIp = $_SERVER['REMOTE_ADDR'] ?? 'unknown';
$ipHash = hash('sha256', $clientIp);
if (!is_dir($rateDir)) {
    @mkdir($rateDir, 0750, true);
}
$rateFile = $rateDir . '/' . $ipHash . '.json';
$now = time();
$window = ['start' => $now, 'count' => 0];
if (file_exists($rateFile)) {
    $parsedRate = json_decode((string)@file_get_contents($rateFile), true);
    if (is_array($parsedRate) && ($now - (int)($parsedRate['start'] ?? 0)) < 60) {
        $window = $parsedRate;
    }
}
$window['count'] = (int)($window['count'] ?? 0) + 1;
@file_put_contents($rateFile, json_encode($window), LOCK_EX);
if ($window['count'] > 60) {
    respond(['ok' => false, 'error' => 'Terlalu banyak permintaan. Coba lagi 1 menit.'], 429);
}

// Validasi API Key (wajib header X-API-Key, constant-time compare)
$expectedKey = (string)($config['api_key'] ?? '');
$providedKey = $_SERVER['HTTP_X_API_KEY'] ?? '';
if ($expectedKey !== '' && !hash_equals($expectedKey, (string)$providedKey)) {
    respond(['ok' => false, 'error' => 'Unauthorized: API Key tidak valid'], 401);
}

// Koneksi MySQL (opsional jika kredensial diisi di config.php)
function getPdo(array $config): ?PDO
{
    $dbName = trim((string)($config['db_name'] ?? ''));
    $dbUser = trim((string)($config['db_user'] ?? ''));
    if ($dbName === '' || $dbUser === '') {
        return null;
    }
    $host = (string)($config['db_host'] ?? 'localhost');
    $pass = (string)($config['db_pass'] ?? '');
    $dsn = "mysql:host={$host};dbname={$dbName};charset=utf8mb4";
    $pdo = new PDO($dsn, $dbUser, $pass, [
        PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION,
        PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
    ]);
    $pdo->exec("
        CREATE TABLE IF NOT EXISTS pos_snapshots (
            id INT UNSIGNED NOT NULL AUTO_INCREMENT,
            store_key VARCHAR(64) NOT NULL UNIQUE,
            branch_code VARCHAR(64) NOT NULL DEFAULT 'ARA-SATU',
            snapshot_json LONGTEXT NOT NULL,
            total_products INT NOT NULL DEFAULT 0,
            total_sales INT NOT NULL DEFAULT 0,
            updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
            PRIMARY KEY (id)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
    ");
    $pdo->exec("
        CREATE TABLE IF NOT EXISTS pos_sales_log (
            id INT UNSIGNED NOT NULL AUTO_INCREMENT,
            invoice_no VARCHAR(64) NOT NULL UNIQUE,
            sale_date DATETIME NOT NULL,
            cabang VARCHAR(64) NOT NULL,
            operator_name VARCHAR(64) NOT NULL,
            customer_name VARCHAR(128) NOT NULL,
            price_tier VARCHAR(32) NOT NULL,
            payment_method VARCHAR(32) NOT NULL,
            total_amount DECIMAL(15,2) NOT NULL DEFAULT 0,
            profit_amount DECIMAL(15,2) NOT NULL DEFAULT 0,
            items_count INT NOT NULL DEFAULT 0,
            synced_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
            PRIMARY KEY (id)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
    ");
    return $pdo;
}

function saveRollingBackup(string $backupDir, string $currentFile): void
{
    if (!file_exists($currentFile)) {
        return;
    }
    if (!is_dir($backupDir)) {
        @mkdir($backupDir, 0750, true);
    }
    $bakName = $backupDir . '/snapshot_' . date('Ymd_His') . '.json';
    @copy($currentFile, $bakName);
    $files = glob($backupDir . '/snapshot_*.json') ?: [];
    rsort($files);
    foreach (array_slice($files, 5) as $old) {
        @unlink($old);
    }
}

$action = $_GET['action'] ?? 'health';

try {
    $pdo = getPdo($config);
    $storageMode = $pdo !== null ? 'mysql' : 'json_file_with_rolling_backup';

    if ($action === 'health') {
        respond([
            'ok' => true,
            'service' => 'TokoAra Hardened API (adinnugraha.site/toko-ara/api)',
            'storage_mode' => $storageMode,
            'server_time' => date('Y-m-d H:i:s'),
        ]);
    }

    if ($action === 'sync_push') {
        if (($_SERVER['REQUEST_METHOD'] ?? 'GET') !== 'POST') {
            respond(['ok' => false, 'error' => 'Gunakan metode POST'], 405);
        }
        $contentLength = (int)($_SERVER['CONTENT_LENGTH'] ?? 0);
        if ($contentLength > 10 * 1024 * 1024) {
            respond(['ok' => false, 'error' => 'Ukuran data melebihi batas 10 MB'], 413);
        }
        $rawBody = (string)file_get_contents('php://input');
        $body = json_decode($rawBody, true);
        if (!is_array($body) || !isset($body['snapshot']) || !is_array($body['snapshot'])) {
            respond(['ok' => false, 'error' => 'Payload snapshot JSON tidak valid'], 400);
        }

        $branchCode = preg_replace('/[^A-Za-z0-9 _\-]/', '', (string)($body['branch_code'] ?? 'ARA-SATU'));
        $snapshot = $body['snapshot'];
        $snapshotJson = json_encode($snapshot, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES);
        $totalProducts = isset($snapshot['products']) && is_array($snapshot['products']) ? count($snapshot['products']) : 0;
        $totalSales = isset($snapshot['sales']) && is_array($snapshot['sales']) ? count($snapshot['sales']) : 0;

        // Always keep rolling server-side backup before overwriting
        saveRollingBackup($backupDir, $storageFile);
        file_put_contents($storageFile, json_encode([
            'branch_code' => $branchCode,
            'updated_at' => date('c'),
            'snapshot' => $snapshot,
        ], JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES), LOCK_EX);

        if ($pdo !== null) {
            $stmt = $pdo->prepare("
                INSERT INTO pos_snapshots (store_key, branch_code, snapshot_json, total_products, total_sales, updated_at)
                VALUES ('main', :branch_code, :snapshot_json, :total_products, :total_sales, NOW())
                ON DUPLICATE KEY UPDATE
                    branch_code = VALUES(branch_code),
                    snapshot_json = VALUES(snapshot_json),
                    total_products = VALUES(total_products),
                    total_sales = VALUES(total_sales),
                    updated_at = NOW()
            ");
            $stmt->execute([
                ':branch_code' => $branchCode,
                ':snapshot_json' => $snapshotJson,
                ':total_products' => $totalProducts,
                ':total_sales' => $totalSales,
            ]);
        }

        respond([
            'ok' => true,
            'storage_mode' => $storageMode,
            'message' => "Tersimpan aman + backup server ({$totalProducts} barang, {$totalSales} nota)",
            'updated_at' => date('Y-m-d H:i:s'),
        ]);
    }

    if ($action === 'sync_pull') {
        if ($pdo !== null) {
            $stmt = $pdo->query("SELECT snapshot_json, updated_at FROM pos_snapshots WHERE store_key = 'main' LIMIT 1");
            $row = $stmt ? $stmt->fetch() : false;
            if ($row) {
                respond([
                    'ok' => true,
                    'storage_mode' => 'mysql',
                    'updated_at' => $row['updated_at'],
                    'snapshot' => json_decode((string)$row['snapshot_json'], true),
                ]);
            }
        }
        if (!file_exists($storageFile)) {
            respond(['ok' => false, 'message' => 'Belum ada data di server Hostinger']);
        }
        $saved = json_decode((string)file_get_contents($storageFile), true);
        respond([
            'ok' => true,
            'storage_mode' => $storageMode,
            'updated_at' => $saved['updated_at'] ?? null,
            'snapshot' => $saved['snapshot'] ?? null,
        ]);
    }

    respond(['ok' => false, 'error' => 'Action tidak dikenali'], 404);
} catch (Throwable $e) {
    respond([
        'ok' => false,
        'error' => 'Terjadi kesalahan server.',
    ], 500);
}
