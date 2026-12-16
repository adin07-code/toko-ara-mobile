<?php
declare(strict_types=1);

/**
 * Toko Ara POS — Backend API untuk Hostinger (https://toko.adinnugraha.site/api/)
 * Mendukung MySQL (PDO) dengan fallback aman ke file JSON privat di folder storage/.
 */

header('Content-Type: application/json; charset=utf-8');

$configPath = __DIR__ . '/config.php';
$config = file_exists($configPath)
    ? require $configPath
    : require __DIR__ . '/config.example.php';

// CORS Headers
$origin = $_SERVER['HTTP_ORIGIN'] ?? '';
$allowedOrigins = $config['allowed_origins'] ?? [];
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

// Validasi API Key
$expectedKey = (string)($config['api_key'] ?? '');
$providedKey = $_SERVER['HTTP_X_API_KEY'] ?? ($_GET['api_key'] ?? '');
if ($expectedKey !== '' && !hash_equals($expectedKey, (string)$providedKey)) {
    respond(['ok' => false, 'error' => 'Unauthorized: API Key tidak valid'], 401);
}

// Koneksi MySQL (opsional jika kredensial sudah diisi di config.php)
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
    // Pastikan tabel tersedia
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

$storageDir = __DIR__ . '/storage';
$storageFile = $storageDir . '/toko_ara_snapshot.json';

$action = $_GET['action'] ?? 'health';

try {
    $pdo = getPdo($config);
    $storageMode = $pdo !== null ? 'mysql' : 'json_file';

    if ($action === 'health') {
        respond([
            'ok' => true,
            'service' => 'Toko Ara POS API (toko.adinnugraha.site)',
            'storage_mode' => $storageMode,
            'server_time' => date('Y-m-d H:i:s'),
        ]);
    }

    if ($action === 'sync_push') {
        if (($_SERVER['REQUEST_METHOD'] ?? 'GET') !== 'POST') {
            respond(['ok' => false, 'error' => 'Gunakan metode POST'], 405);
        }
        $rawBody = file_get_contents('php://input');
        $body = json_decode((string)$rawBody, true);
        if (!is_array($body) || !isset($body['snapshot']) || !is_array($body['snapshot'])) {
            respond(['ok' => false, 'error' => 'Payload snapshot JSON tidak valid'], 400);
        }

        $branchCode = (string)($body['branch_code'] ?? 'ARA-SATU');
        $snapshot = $body['snapshot'];
        $snapshotJson = json_encode($snapshot, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES);
        $totalProducts = isset($snapshot['products']) && is_array($snapshot['products']) ? count($snapshot['products']) : 0;
        $totalSales = isset($snapshot['sales']) && is_array($snapshot['sales']) ? count($snapshot['sales']) : 0;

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

            // Mirror ringkasan transaksi penjualan ke tabel pos_sales_log
            if (isset($snapshot['sales']) && is_array($snapshot['sales'])) {
                $logStmt = $pdo->prepare("
                    INSERT INTO pos_sales_log
                        (invoice_no, sale_date, cabang, operator_name, customer_name, price_tier, payment_method, total_amount, profit_amount, items_count, synced_at)
                    VALUES
                        (:invoice_no, :sale_date, :cabang, :operator_name, :customer_name, :price_tier, :payment_method, :total_amount, :profit_amount, :items_count, NOW())
                    ON DUPLICATE KEY UPDATE
                        total_amount = VALUES(total_amount),
                        profit_amount = VALUES(profit_amount),
                        synced_at = NOW()
                ");
                foreach ($snapshot['sales'] as $sale) {
                    if (!is_array($sale) || empty($sale['invoiceNo'])) {
                        continue;
                    }
                    $total = (float)($sale['total'] ?? 0);
                    $cost = (float)($sale['totalCost'] ?? 0);
                    $dateStr = date('Y-m-d H:i:s', strtotime((string)($sale['date'] ?? 'now')));
                    $logStmt->execute([
                        ':invoice_no' => (string)$sale['invoiceNo'],
                        ':sale_date' => $dateStr,
                        ':cabang' => (string)($sale['cabang'] ?? $branchCode),
                        ':operator_name' => (string)($sale['operatorName'] ?? 'ADMIN'),
                        ':customer_name' => (string)($sale['customerName'] ?? 'UMUM'),
                        ':price_tier' => (string)($sale['priceTier'] ?? 'UMUM'),
                        ':payment_method' => (string)($sale['paymentMethod'] ?? 'TUNAI'),
                        ':total_amount' => $total,
                        ':profit_amount' => $total - $cost,
                        ':items_count' => isset($sale['items']) && is_array($sale['items']) ? count($sale['items']) : 0,
                    ]);
                }
            }
        } else {
            if (!is_dir($storageDir)) {
                mkdir($storageDir, 0750, true);
            }
            file_put_contents($storageFile, json_encode([
                'branch_code' => $branchCode,
                'updated_at' => date('c'),
                'snapshot' => $snapshot,
            ], JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES), LOCK_EX);
        }

        respond([
            'ok' => true,
            'storage_mode' => $storageMode,
            'message' => "Tersinkron ke Hostinger ({$totalProducts} produk, {$totalSales} penjualan)",
            'updated_at' => date('Y-m-d H:i:s'),
        ]);
    }

    if ($action === 'sync_pull') {
        if ($pdo !== null) {
            $stmt = $pdo->query("SELECT snapshot_json, updated_at FROM pos_snapshots WHERE store_key = 'main' LIMIT 1");
            $row = $stmt ? $stmt->fetch() : false;
            if (!$row) {
                respond(['ok' => false, 'message' => 'Belum ada data di server Hostinger']);
            }
            respond([
                'ok' => true,
                'storage_mode' => 'mysql',
                'updated_at' => $row['updated_at'],
                'snapshot' => json_decode((string)$row['snapshot_json'], true),
            ]);
        }

        if (!file_exists($storageFile)) {
            respond(['ok' => false, 'message' => 'Belum ada data di server Hostinger']);
        }
        $saved = json_decode((string)file_get_contents($storageFile), true);
        respond([
            'ok' => true,
            'storage_mode' => 'json_file',
            'updated_at' => $saved['updated_at'] ?? null,
            'snapshot' => $saved['snapshot'] ?? null,
        ]);
    }

    respond(['ok' => false, 'error' => 'Action tidak dikenali'], 404);
} catch (Throwable $e) {
    respond([
        'ok' => false,
        'error' => 'Terjadi kesalahan server: ' . $e->getMessage(),
    ], 500);
}
