-- Skema Database MySQL Multi-Toko & Audit untuk GSI POS (Griya Sarana Informatika) v2.2.0
-- Import file ini via phpMyAdmin di hPanel Hostinger (aman dijalankan ulang / idempotent)

-- 1. Snapshot Sync (Backward-Compatible dengan client mobile/PWA)
CREATE TABLE IF NOT EXISTS `pos_snapshots` (
  `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
  `store_key` VARCHAR(64) NOT NULL UNIQUE,
  `branch_code` VARCHAR(64) NOT NULL DEFAULT 'GSI PUSAT',
  `sync_revision` INT UNSIGNED NOT NULL DEFAULT 1,
  `idempotency_key` VARCHAR(128) NULL,
  `snapshot_json` LONGTEXT NOT NULL,
  `total_products` INT NOT NULL DEFAULT 0,
  `total_sales` INT NOT NULL DEFAULT 0,
  `updated_at` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 2. Log Penjualan per Cabang & Terminal ({STORE}-{TERMINAL}-{YYYYMMDD}-{SEQ})
CREATE TABLE IF NOT EXISTS `pos_sales_log` (
  `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
  `invoice_no` VARCHAR(64) NOT NULL UNIQUE,
  `idempotency_key` VARCHAR(128) NULL UNIQUE,
  `sale_date` DATETIME NOT NULL,
  `cabang` VARCHAR(64) NOT NULL,
  `terminal_id` VARCHAR(32) NOT NULL DEFAULT 'POS-01',
  `operator_name` VARCHAR(64) NOT NULL,
  `customer_name` VARCHAR(128) NOT NULL,
  `price_tier` VARCHAR(32) NOT NULL,
  `payment_method` VARCHAR(32) NOT NULL,
  `total_amount` DECIMAL(15,2) NOT NULL DEFAULT 0,
  `profit_amount` DECIMAL(15,2) NOT NULL DEFAULT 0,
  `items_count` INT NOT NULL DEFAULT 0,
  `is_voided` TINYINT(1) NOT NULL DEFAULT 0,
  `void_reason` VARCHAR(255) NULL,
  `synced_at` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  INDEX `idx_sale_date` (`sale_date`),
  INDEX `idx_cabang` (`cabang`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 3. Master Cabang Multi-Toko
CREATE TABLE IF NOT EXISTS `gsi_branches` (
  `store_id` VARCHAR(64) NOT NULL,
  `store_name` VARCHAR(128) NOT NULL,
  `address` VARCHAR(255) NOT NULL DEFAULT '-',
  `phone` VARCHAR(32) NOT NULL DEFAULT '-',
  `is_central_warehouse` TINYINT(1) NOT NULL DEFAULT 0,
  `created_at` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`store_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

INSERT IGNORE INTO `gsi_branches` (`store_id`, `store_name`, `address`, `is_central_warehouse`) VALUES
  ('GSI PUSAT', 'GSI PUSAT', 'Gudang Induk & Toko Pusat GSI', 1),
  ('CBG-01', 'GSI CABANG 1', 'Toko Cabang 1 GSI', 0);

-- 4. Master User & RBAC per Cabang (Termasuk SoD, Plafon B2B, & Penugasan Sementara)
CREATE TABLE IF NOT EXISTS `gsi_users_rbac` (
  `user_id` VARCHAR(64) NOT NULL,
  `username` VARCHAR(64) NOT NULL UNIQUE,
  `password_hash` VARCHAR(128) NOT NULL,
  `full_name` VARCHAR(128) NOT NULL,
  `role` ENUM('admin','kepalaCabang','kasir','kurir','reseller','pelanggan') NOT NULL DEFAULT 'pelanggan',
  `primary_store_id` VARCHAR(64) NOT NULL DEFAULT 'GSI PUSAT',
  `terminal_id` VARCHAR(32) NOT NULL DEFAULT 'POS-01',
  `temp_assigned_store_id` VARCHAR(64) NULL,
  `temp_assignment_until` DATETIME NULL,
  `force_password_change` TINYINT(1) NOT NULL DEFAULT 0,
  `can_receiving_restock` TINYINT(1) NOT NULL DEFAULT 0,
  `can_stock_opname` TINYINT(1) NOT NULL DEFAULT 0,
  `can_request_void` TINYINT(1) NOT NULL DEFAULT 1,
  `max_discount_percent` DECIMAL(5,2) NOT NULL DEFAULT 5.00,
  `credit_limit` DECIMAL(15,2) NOT NULL DEFAULT 0.00,
  `used_credit` DECIMAL(15,2) NOT NULL DEFAULT 0.00,
  `contract_discount_percent` DECIMAL(5,2) NOT NULL DEFAULT 0.00,
  `updated_at` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`user_id`),
  INDEX `idx_primary_store` (`primary_store_id`),
  CONSTRAINT `fk_users_primary_store` FOREIGN KEY (`primary_store_id`) REFERENCES `gsi_branches` (`store_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 5. Isolasi Saldo Stok per Lokasi: (store_id, product_id, uom_code)
CREATE TABLE IF NOT EXISTS `gsi_inventory_balances` (
  `store_id` VARCHAR(64) NOT NULL,
  `product_id` VARCHAR(64) NOT NULL,
  `uom_code` VARCHAR(16) NOT NULL DEFAULT 'BASE',
  `on_hand_qty` INT NOT NULL DEFAULT 0,
  `reserved_qty` INT NOT NULL DEFAULT 0,
  `in_transit_qty` INT NOT NULL DEFAULT 0,
  `updated_at` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`store_id`, `product_id`, `uom_code`),
  CONSTRAINT `fk_inv_store` FOREIGN KEY (`store_id`) REFERENCES `gsi_branches` (`store_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 6. Transfer Stok Antar Cabang (DRAFT -> APPROVED -> IN_TRANSIT -> RECEIVED_PARTIAL / RECEIVED_FULL / CANCELLED)
CREATE TABLE IF NOT EXISTS `gsi_stock_transfers` (
  `transfer_id` VARCHAR(64) NOT NULL,
  `transfer_no` VARCHAR(64) NOT NULL UNIQUE,
  `from_store_id` VARCHAR(64) NOT NULL,
  `to_store_id` VARCHAR(64) NOT NULL,
  `status` ENUM('DRAFT','APPROVED','IN_TRANSIT','RECEIVED_PARTIAL','RECEIVED_FULL','CANCELLED') NOT NULL DEFAULT 'DRAFT',
  `product_id` VARCHAR(64) NOT NULL,
  `product_name` VARCHAR(160) NOT NULL,
  `uom_code` VARCHAR(16) NOT NULL DEFAULT 'PCS',
  `isi_packing` INT NOT NULL DEFAULT 1,
  `qty_requested` INT NOT NULL,
  `qty_sent` INT NOT NULL DEFAULT 0,
  `qty_received` INT NOT NULL DEFAULT 0,
  `qty_damaged` INT NOT NULL DEFAULT 0,
  `created_by` VARCHAR(128) NOT NULL,
  `approved_by` VARCHAR(128) NULL,
  `received_by` VARCHAR(128) NULL,
  `note` VARCHAR(255) NULL,
  `created_at` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `received_at` DATETIME NULL,
  PRIMARY KEY (`transfer_id`),
  INDEX `idx_trf_from_to` (`from_store_id`, `to_store_id`, `status`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 7. Jurnal Audit Immutable (Append-Only Ledger — Tidak Boleh UPDATE/DELETE!)
CREATE TABLE IF NOT EXISTS `gsi_audit_journal` (
  `journal_id` VARCHAR(64) NOT NULL,
  `journal_no` VARCHAR(64) NOT NULL UNIQUE,
  `store_id` VARCHAR(64) NOT NULL DEFAULT 'GSI PUSAT',
  `entry_type` VARCHAR(40) NOT NULL,
  `ref_no` VARCHAR(64) NOT NULL,
  `debit_account` VARCHAR(128) NOT NULL,
  `credit_account` VARCHAR(128) NOT NULL,
  `amount` DECIMAL(15,2) NOT NULL DEFAULT 0.00,
  `actor` VARCHAR(128) NOT NULL,
  `role` VARCHAR(32) NOT NULL,
  `is_reversal` TINYINT(1) NOT NULL DEFAULT 0,
  `reversed_ref_no` VARCHAR(64) NULL,
  `note` TEXT NULL,
  `created_at` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`journal_id`),
  INDEX `idx_jrn_store_date` (`store_id`, `created_at`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 8. Persetujuan Berjenjang Void & Diskon per Cabang
CREATE TABLE IF NOT EXISTS `gsi_approval_requests` (
  `request_id` VARCHAR(64) NOT NULL,
  `request_no` VARCHAR(64) NOT NULL UNIQUE,
  `store_id` VARCHAR(64) NOT NULL,
  `request_type` ENUM('VOID_SALE','DISCOUNT_OVERRIDE') NOT NULL,
  `status` ENUM('PENDING','APPROVED','REJECTED') NOT NULL DEFAULT 'PENDING',
  `target_id` VARCHAR(64) NOT NULL,
  `target_ref_no` VARCHAR(64) NOT NULL,
  `requested_value` DECIMAL(15,2) NOT NULL DEFAULT 0.00,
  `reason` VARCHAR(255) NOT NULL,
  `requested_by` VARCHAR(128) NOT NULL,
  `reviewed_by` VARCHAR(128) NULL,
  `created_at` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `reviewed_at` DATETIME NULL,
  PRIMARY KEY (`request_id`),
  INDEX `idx_apr_store_status` (`store_id`, `status`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 9. Rekap Setoran COD Kurir Terpisah dari Laci Kasir
CREATE TABLE IF NOT EXISTS `gsi_courier_settlements` (
  `settlement_id` VARCHAR(64) NOT NULL,
  `settlement_no` VARCHAR(64) NOT NULL UNIQUE,
  `store_id` VARCHAR(64) NOT NULL,
  `courier_name` VARCHAR(128) NOT NULL,
  `orders_json` TEXT NOT NULL,
  `expected_cod` DECIMAL(15,2) NOT NULL DEFAULT 0.00,
  `deposited_cod` DECIMAL(15,2) NOT NULL DEFAULT 0.00,
  `variance` DECIMAL(15,2) GENERATED ALWAYS AS (`deposited_cod` - `expected_cod`) STORED,
  `received_by` VARCHAR(128) NOT NULL,
  `note` VARCHAR(255) NULL,
  `settled_at` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`settlement_id`),
  INDEX `idx_cod_store_date` (`store_id`, `settled_at`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 10. Sync Cursor per Cabang & Device (Event/Cursor Sync tanpa Overwrite)
CREATE TABLE IF NOT EXISTS `gsi_sync_cursors` (
  `device_id` VARCHAR(64) NOT NULL,
  `store_id` VARCHAR(64) NOT NULL,
  `last_cursor` BIGINT UNSIGNED NOT NULL DEFAULT 0,
  `last_synced_at` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`device_id`, `store_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
