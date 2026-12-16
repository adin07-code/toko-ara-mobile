-- Skema Database MySQL untuk Toko Ara POS (Griya Sarana Informatika)
-- Import file ini via phpMyAdmin di hPanel Hostinger

CREATE TABLE IF NOT EXISTS `pos_snapshots` (
  `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
  `store_key` VARCHAR(64) NOT NULL UNIQUE,
  `branch_code` VARCHAR(64) NOT NULL DEFAULT 'ARA-SATU',
  `snapshot_json` LONGTEXT NOT NULL,
  `total_products` INT NOT NULL DEFAULT 0,
  `total_sales` INT NOT NULL DEFAULT 0,
  `updated_at` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `pos_sales_log` (
  `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
  `invoice_no` VARCHAR(64) NOT NULL UNIQUE,
  `sale_date` DATETIME NOT NULL,
  `cabang` VARCHAR(64) NOT NULL,
  `operator_name` VARCHAR(64) NOT NULL,
  `customer_name` VARCHAR(128) NOT NULL,
  `price_tier` VARCHAR(32) NOT NULL,
  `payment_method` VARCHAR(32) NOT NULL,
  `total_amount` DECIMAL(15,2) NOT NULL DEFAULT 0,
  `profit_amount` DECIMAL(15,2) NOT NULL DEFAULT 0,
  `items_count` INT NOT NULL DEFAULT 0,
  `synced_at` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  INDEX `idx_sale_date` (`sale_date`),
  INDEX `idx_cabang` (`cabang`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
