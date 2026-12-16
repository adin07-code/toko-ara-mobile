use std::ffi::CStr;
use std::os::raw::c_char;

/// Hitung subtotal baris keranjang (qty * harga - diskon%) dengan presisi Rust.
#[no_mangle]
pub extern "C" fn gsi_calc_line_total(qty: i32, unit_price: f64, disc_percent: f64) -> f64 {
    if qty <= 0 || unit_price < 0.0 {
        return 0.0;
    }
    let clamped_disc = disc_percent.clamp(0.0, 100.0);
    let gross = (qty as f64) * unit_price;
    let net = gross * (1.0 - (clamped_disc / 100.0));
    net.round()
}

/// Hitung persentase margin profit dari omzet dan total modal.
#[no_mangle]
pub extern "C" fn gsi_calc_margin_pct(revenue: f64, cost: f64) -> f64 {
    if revenue <= 0.0 {
        return 0.0;
    }
    let profit = revenue - cost;
    ((profit / revenue) * 1000.0).round() / 10.0
}

/// Hitung kembalian (positif = kembalian, negatif = sisa piutang).
#[no_mangle]
pub extern "C" fn gsi_calc_change(total: f64, paid: f64) -> f64 {
    (paid - total).round()
}

/// Hitung valuasi aset stok barang.
#[no_mangle]
pub extern "C" fn gsi_calc_stock_value(stock_base: i32, base_cost: f64) -> f64 {
    if stock_base <= 0 || base_cost <= 0.0 {
        return 0.0;
    }
    ((stock_base as f64) * base_cost).round()
}

/// Verifikasi checksum standar EAN-13 (return 1 = valid EAN-13, 0 = kode internal/non-EAN13).
#[no_mangle]
pub extern "C" fn gsi_verify_ean13(barcode_ptr: *const c_char) -> i32 {
    if barcode_ptr.is_null() {
        return 0;
    }
    let c_str = unsafe { CStr::from_ptr(barcode_ptr) };
    let Ok(s) = c_str.to_str() else {
        return 0;
    };
    let trimmed = s.trim();
    if trimmed.len() != 13 || !trimmed.bytes().all(|b| b.is_ascii_digit()) {
        return 0;
    }
    let digits: Vec<u32> = trimmed.bytes().map(|b| (b - b'0') as u32).collect();
    let mut sum = 0u32;
    for (i, &d) in digits.iter().take(12).enumerate() {
        sum += if i % 2 == 0 { d } else { d * 3 };
    }
    let check = (10 - (sum % 10)) % 10;
    if check == digits[12] { 1 } else { 0 }
}

/// Nomor versi integer engine Rust (100 = v1.0.0) untuk handshake FFI.
#[no_mangle]
pub extern "C" fn gsi_engine_version() -> i32 {
    100
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::ffi::CString;

    #[test]
    fn test_calculations() {
        assert_eq!(gsi_calc_line_total(2, 14000.0, 10.0), 25200.0);
        assert_eq!(gsi_calc_margin_pct(100000.0, 78000.0), 22.0);
        assert_eq!(gsi_calc_change(14000.0, 20000.0), 6000.0);
        assert_eq!(gsi_calc_stock_value(48, 10800.0), 518400.0);
        assert_eq!(gsi_engine_version(), 100);
    }

    #[test]
    fn test_ean13() {
        let valid = CString::new("8886022941512").unwrap();
        let invalid = CString::new("8886022941519").unwrap();
        let internal = CString::new("ABCTGISI2").unwrap();
        assert_eq!(gsi_verify_ean13(valid.as_ptr()), 1);
        assert_eq!(gsi_verify_ean13(invalid.as_ptr()), 0);
        assert_eq!(gsi_verify_ean13(internal.as_ptr()), 0);
    }
}
