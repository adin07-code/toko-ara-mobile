<?php
/**
 * Salin file ini menjadi config.php di folder public_html/api/ pada subdomain toko.adinnugraha.site
 * dan isi kredensial Database MySQL dari hPanel Hostinger Anda.
 */
return [
    // Ganti API Key ini dan samakan dengan yang diisi di menu Cloud Sync aplikasi HP
    'api_key' => 'GSI-TOKO-ARA-2026-KEY',

    // Kredensial MySQL dari Hostinger hPanel -> Databases
    // Jika belum mengisi MySQL (db_name kosong), API otomatis menggunakan fallback storage JSON privat.
    'db_host' => 'localhost',
    'db_name' => '',
    'db_user' => '',
    'db_pass' => '',

    // Domain yang diizinkan mengakses API dari browser (Web App)
    'allowed_origins' => [
        'https://toko.adinnugraha.site',
        'https://adinnugraha.site',
        'https://www.adinnugraha.site',
    ],
];
