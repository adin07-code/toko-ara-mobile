# Panduan Menghubungkan ke GitHub (`adin07-code`) & Hostinger (`toko.adinnugraha.site`)

Proyek ini sudah dikonfigurasi sepenuhnya untuk:
- **GitHub:** `https://github.com/adin07-code/toko-ara-mobile`
- **Hostinger Web App:** `https://toko.adinnugraha.site`
- **Halaman Download APK:** `https://toko.adinnugraha.site/download.html`
- **Backend API Sinkronisasi:** `https://toko.adinnugraha.site/api/index.php`

---

## Langkah 1: Push ke GitHub (`adin07-code`)
1. Buka https://github.com/new (login sebagai **adin07-code**).
2. Buat repository baru bernama **`toko-ara-mobile`** (tanpa mencentang README/.gitignore karena sudah tersedia secara lokal).
3. Jalankan perintah berikut di terminal (dari folder `toko_ara_mobile`):
   ```powershell
   git push -u origin main
   ```

---

## Langkah 2: Buat Subdomain & Database di Hostinger hPanel
1. Masuk ke **hPanel Hostinger** untuk domain `adinnugraha.site`.
2. Buka menu **Websites → Domains → Subdomains**, lalu buat subdomain:
   - Subdomain: **`toko`** (menjadi `toko.adinnugraha.site`)
   - Pastikan **SSL (HTTPS)** aktif untuk `toko.adinnugraha.site`.
3. *(Opsional tapi disarankan)* Buka **Databases → Management**:
   - Buat database MySQL baru (mis. `uXXXX_toko_ara`), simpan **DB Name**, **Username**, dan **Password**.
   - Masuk ke **phpMyAdmin**, pilih database tersebut, lalu **Import** file `hostinger_backend/api/database.sql`.

---

## Langkah 3: Deploy ke Hostinger (Pilih salah satu)

### Cara A — Otomatis via GitHub Actions (Direkomendasikan)
Setiap kali Anda `git push` ke branch `main`, GitHub otomatis men-test, mem-build Web + APK, dan mengunggahnya ke `toko.adinnugraha.site`:
1. Di **Hostinger hPanel → Files → FTP Accounts**, buat/lihat akun FTP yang mengarah ke folder subdomain `public_html/toko` (atau folder root subdomain `toko.adinnugraha.site`).
2. Di GitHub repo **`adin07-code/toko-ara-mobile` → Settings → Secrets and variables → Actions**, tambahkan Repository Secrets:
   - `HOSTINGER_FTP_SERVER` : IP / hostname FTP Hostinger (contoh `ftp.adinnugraha.site` atau IP FTP di hPanel)
   - `HOSTINGER_FTP_USERNAME` : Username FTP Hostinger
   - `HOSTINGER_FTP_PASSWORD` : Password FTP Hostinger
   - `HOSTINGER_FTP_DIR` : `/` (atau `/public_html/toko/` sesuai root akun FTP Anda)
3. Jalankan ulang workflow di tab **Actions** (atau `git push`).

### Cara B — Upload Langsung 1 Folder (`hostinger_deploy_bundle/`)
Di folder proyek sudah disiapkan bundle siap upload (`hostinger_deploy_bundle/`):
1. Upload seluruh isi `hostinger_deploy_bundle/` ke folder root subdomain `toko.adinnugraha.site` di **Hostinger File Manager**.
2. Buka folder `api/`, salin `config.example.php` menjadi `config.php`, lalu isi `db_name`, `db_user`, `db_pass` (dan ganti `api_key` jika diinginkan).
   *(Jika `db_name` dikosongkan, API tetap langsung bekerja menggunakan penyimpanan JSON privat di `api/storage/`!)*

---

## Langkah 4: Tes Sinkronisasi dari HP Android
1. Instal APK dari `https://toko.adinnugraha.site/download.html` (atau file `TokoAraPOS-v1.0.0-release.apk`).
2. Di aplikasi **Toko Ara POS**, ketuk ikon **Awan (Cloud Sync)** di pojok kanan atas.
3. URL default sudah terisi `https://toko.adinnugraha.site/api` — ketuk **Tes Koneksi**, lalu **Simpan & Unggah Data ke Hostinger** atau aktifkan **Auto-Sync**.
