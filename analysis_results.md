# 🔍 Analisis Kode Lengkap — Monitoring Tanaman & Pet Feeder

Berikut hasil analisis menyeluruh dari 3 layer: **ESP32 Firmware**, **PHP Backend**, dan **Flutter App**.

---

## 🔴 MASALAH KRITIS (Harus diperbaiki)

### 1. Servo & Pompa Bisa Tabrakan (Race Condition)
**File**: [esp32_feeder.ino](file:///d:/Folder%20Baru%20(3)/monitoring_tanaman_dan_pet_feeder/flutter_application_1/pet_feeder/esp32_feeder/esp32_feeder.ino#L172-L177)

```cpp
// Cek pakan manual dan relay pompa setiap 2 detik
if (millis() - lastManualCheck >= 2000) {
    checkManualFeed();  // ← Bisa memutar servo
    checkRelay();       // ← Bisa menyalakan pompa
    lastManualCheck = millis();
}
```

**Masalah**: `checkManualFeed()` memanggil `feedFish()` yang menggunakan `delay(1000)` untuk memutar servo. Saat servo sedang berputar (blocking delay), pompa bisa dinyalakan atau dimatikan di iterasi sebelumnya, dan **tidak ada mekanisme locking** yang mencegah servo berputar saat pompa sedang aktif atau sebaliknya. Lebih parah lagi:

- Di jadwal otomatis (line 129-142), ada `delay(60000)` (1 menit!) yang **memblokir seluruh loop**, termasuk pembacaan pH, pengecekan relay, dan update LCD.
- Jika user menekan manual feed dari Flutter **tepat saat jadwal otomatis**, servo bisa berputar 2x berturut-turut.

> [!WARNING]
> `delay(60000)` di line 134 & 142 adalah masalah paling kritis. Selama 1 menit penuh, ESP32 **tidak bisa melakukan apa-apa** — tidak bisa cek relay, tidak bisa baca pH, tidak bisa update LCD, dan tidak bisa merespons manual feed.

---

### 2. `last_seen` Tidak Pernah Di-update oleh ESP32
**File**: [ph_api.php](file:///d:/Folder%20Baru%20(3)/monitoring_tanaman_dan_pet_feeder/flutter_application_1/pet_feeder/ph_api.php#L13)

```php
$sql = "UPDATE ph_data SET ph = ?, voltage = ? WHERE id = 1";
```

Query ini **hanya update `ph` dan `voltage`**, tapi **tidak update `last_seen`**. Padahal Flutter mengandalkan `last_seen` untuk menentukan status Online/Offline.

**Dampak**: Status ESP32 di dashboard (`_isEsp32Online`) kemungkinan **selalu `false`** (Offline), meskipun ESP32 sebenarnya aktif mengirim data.

**Fix yang dibutuhkan**:
```php
$sql = "UPDATE ph_data SET ph = ?, voltage = ?, last_seen = NOW() WHERE id = 1";
```

---

### 3. Teks "Terakhir diperbarui 2 mnt lalu" Adalah Hardcode
**File**: [dashboard_page.dart](file:///d:/Folder%20Baru%20(3)/monitoring_tanaman_dan_pet_feeder/flutter_application_1/lib/dashboard_page.dart#L389-L393)

```dart
const Align(
  alignment: Alignment.centerLeft,
  child: Text(
    'Terakhir diperbarui 2 mnt lalu', // ← HARDCODE!
    ...
  ),
),
```

Teks ini tidak dinamis — selalu menampilkan "2 mnt lalu" meskipun data sudah lama tidak diperbarui. Ini **menyesatkan pengguna**.

---

### 4. Teks "Optimal" & "Normal" Selalu Hardcode (Tidak Berdasarkan Nilai pH)
**File**: [ph_page.dart](file:///d:/Folder%20Baru%20(3)/monitoring_tanaman_dan_pet_feeder/flutter_application_1/lib/ph_page.dart#L161-L167) dan [dashboard_page.dart](file:///d:/Folder%20Baru%20(3)/monitoring_tanaman_dan_pet_feeder/flutter_application_1/lib/dashboard_page.dart#L372-L377)

Badge "Optimal" di halaman pH dan teks "Normal" di dashboard **selalu tampil** tanpa pengecekan apakah pH benar-benar di range normal (6.5-8.5 untuk ikan). Jika pH = 3.0 (sangat asam), tetap tampil "Optimal/Normal".

---

### 5. Riwayat pH Menggunakan Data Dummy
**File**: [ph_page.dart](file:///d:/Folder%20Baru%20(3)/monitoring_tanaman_dan_pet_feeder/flutter_application_1/lib/ph_page.dart#L432)

```dart
final List<double> values = [0.8, 0.5, 0.6, 0.3, 0.7, 0.4, 0.2]; // ← DUMMY!
```

Chart "Riwayat pH 7 hari terakhir" menggunakan data statis yang di-hardcode. Tidak ada query ke database untuk mengambil data historis. Backend juga **tidak menyimpan histori pH** — hanya 1 baris (`id=1`) yang terus di-overwrite.

---

### 6. Durasi Pompa Menyala Adalah Hardcode
**File**: [pompa_page.dart](file:///d:/Folder%20Baru%20(3)/monitoring_tanaman_dan_pet_feeder/flutter_application_1/lib/pompa_page.dart#L355)

```dart
Text(
  _isPumpOn ? '2j 15m' : '-', // ← HARDCODE!
  ...
),
```

Durasi "2j 15m" tidak dihitung secara aktual. Tidak ada pencatatan kapan pompa dinyalakan.

---

## 🟡 MASALAH SEDANG (Sebaiknya diperbaiki)

### 7. `activeDays` Matching Bisa Salah (False Positive)
**File**: [esp32_feeder.ino](file:///d:/Folder%20Baru%20(3)/monitoring_tanaman_dan_pet_feeder/flutter_application_1/pet_feeder/esp32_feeder/esp32_feeder.ino#L115)

```cpp
bool isDayActive = (activeDays.indexOf(currentDayOfWeek) >= 0);
```

`String.indexOf()` melakukan **substring search**, bukan exact match. Contoh:
- `activeDays = "10,11,12"` dan `currentDayOfWeek = "1"` → `indexOf("1")` = **0** (ditemukan!), padahal hari 1 (Senin) **tidak ada** dalam daftar.

Ini tidak akan terjadi dengan data hari (0-6), tapi secara teknis tetap salah karena tidak melakukan proper tokenizing.

---

### 8. Pakan Manual Bisa Stuck Jika Koneksi Terputus
**File**: [esp32_feeder.ino](file:///d:/Folder%20Baru%20(3)/monitoring_tanaman_dan_pet_feeder/flutter_application_1/pet_feeder/esp32_feeder/esp32_feeder.ino#L262-L288)

Alur: Flutter POST `feed` → file `manual_feed.txt` diisi `1` → ESP32 polling GET → detect `1` → putar servo → POST `reset` → file diisi `0`.

**Masalah**: Jika ESP32 berhasil memutar servo tapi **gagal** memanggil `resetManualFeed()` (koneksi putus), maka `manual_feed.txt` tetap `1`. Pada polling berikutnya (2 detik), **servo akan berputar lagi**! Ini bisa terjadi berulang-ulang.

---

### 9. Tidak Ada Validasi Waktu di `_simpanJadwal()`
**File**: [pakan_page.dart](file:///d:/Folder%20Baru%20(3)/monitoring_tanaman_dan_pet_feeder/flutter_application_1/lib/pakan_page.dart#L180-L223)

Fungsi `_simpanJadwal()` langsung mengirim data tanpa memvalidasi apakah:
- Waktu pagi < waktu sore
- Format waktu valid
- Jadwal baru tidak bertabrakan

User bisa saja mengatur jadwal pagi = 22:00 dan sore = 06:00 — yang akan membuat logika di ESP32 tidak bekerja.

---

### 10. `_fedMorning` / `_fedEvening` Tidak Dipakai di Dashboard
**File**: [dashboard_page.dart](file:///d:/Folder%20Baru%20(3)/monitoring_tanaman_dan_pet_feeder/flutter_application_1/lib/dashboard_page.dart#L27-L28)

Variable `_fedMorning` dan `_fedEvening` di-fetch dan disimpan, tapi **tidak pernah ditampilkan** di UI dashboard. Tidak ada indikator visual apakah pakan pagi/sore sudah diberikan hari ini.

---

### 11. Halaman pH Tidak Auto-Refresh
**File**: [ph_page.dart](file:///d:/Folder%20Baru%20(3)/monitoring_tanaman_dan_pet_feeder/flutter_application_1/lib/ph_page.dart#L22-L26)

```dart
@override
void initState() {
    super.initState();
    _fetchPhData(); // Hanya fetch 1x saat masuk halaman
}
```

Berbeda dengan `DashboardPage` dan `PakanPage` yang memiliki `Timer.periodic`, halaman pH **hanya fetch data sekali** saat pertama kali dibuka. Data tidak akan ter-update secara real-time.

---

### 12. `IndexedStack` Membuat Semua Timer Jalan Bersamaan
**File**: [main_screen.dart](file:///d:/Folder%20Baru%20(3)/monitoring_tanaman_dan_pet_feeder/flutter_application_1/lib/main_screen.dart#L36)

```dart
body: IndexedStack(index: _currentIndex, children: _pages),
```

`IndexedStack` menjaga **semua halaman tetap hidup** di memory. Artinya timer di `DashboardPage` (5 detik) DAN `PakanPage` (5 detik) **terus berjalan bersamaan** meskipun user hanya melihat satu halaman. Ini menyebabkan:
- HTTP request yang tidak perlu (masing-masing fetch setiap 5 detik = **minimal 4 request/5 detik** ke server)
- Penggunaan baterai dan bandwidth yang boros

---

### 13. Tidak Ada Handling untuk WiFi Reconnect
**File**: [esp32_feeder.ino](file:///d:/Folder%20Baru%20(3)/monitoring_tanaman_dan_pet_feeder/flutter_application_1/pet_feeder/esp32_feeder/esp32_feeder.ino#L80-L86)

WiFi connect hanya dilakukan di `setup()`. Jika WiFi terputus saat runtime, **tidak ada mekanisme reconnect**. Semua HTTP request akan gagal diam-diam dan ESP32 tidak bisa sinkronisasi jadwal, lapor feeding, atau kirim data pH.

---

## 🟢 MASALAH RINGAN (Nice to fix)

### 14. Keamanan: Password MD5 Tanpa Salt
**File**: [login_api.php](file:///d:/Folder%20Baru%20(3)/monitoring_tanaman_dan_pet_feeder/flutter_application_1/pet_feeder/login_api.php#L19) & [database.sql](file:///d:/Folder%20Baru%20(3)/monitoring_tanaman_dan_pet_feeder/flutter_application_1/pet_feeder/database.sql#L37)

```php
$password = md5($input['password']); // ← Tidak aman
```
MD5 sudah **tidak aman** untuk hashing password. Sebaiknya gunakan `password_hash()` dan `password_verify()`.

---

### 15. Keamanan: SQL Injection di `api.php` (feed_done)
**File**: [api.php](file:///d:/Folder%20Baru%20(3)/monitoring_tanaman_dan_pet_feeder/flutter_application_1/pet_feeder/api.php#L48-L49)

```php
$sql = "UPDATE schedules SET last_fed_morning='$today' WHERE id=1";
```

Meskipun `$today` berasal dari `date()` (tidak dari user input), pola ini tidak menggunakan prepared statements. Di mode `set_mode` (line 69), `$is_auto` juga di-inject langsung. Secara konsistensi, sebaiknya gunakan prepared statements di mana-mana.

---

### 16. `pump_status` di Tabel `schedules` Tidak Digunakan
**File**: [database.sql](file:///d:/Folder%20Baru%20(3)/monitoring_tanaman_dan_pet_feeder/flutter_application_1/pet_feeder/database.sql#L18)

Tabel `schedules` memiliki kolom `pump_status`, tapi relay API menggunakan **file `pump_status.txt`** untuk menyimpan status pompa. Ada inkonsistensi penyimpanan data.

---

### 17. Tidak Ada Logout dari Flutter App
**File**: [main.dart](file:///d:/Folder%20Baru%20(3)/monitoring_tanaman_dan_pet_feeder/flutter_application_1/lib/main.dart)

Setelah login, tidak ada tombol atau mekanisme logout. User harus menutup dan membuka ulang app. File [logout.php](file:///d:/Folder%20Baru%20(3)/monitoring_tanaman_dan_pet_feeder/flutter_application_1/pet_feeder/logout.php) sudah ada tapi tidak digunakan di Flutter.

---

### 18. `print()` Digunakan Alih-alih `debugPrint()` 
**File**: Beberapa tempat di [dashboard_page.dart](file:///d:/Folder%20Baru%20(3)/monitoring_tanaman_dan_pet_feeder/flutter_application_1/lib/dashboard_page.dart#L141) dan [pompa_page.dart](file:///d:/Folder%20Baru%20(3)/monitoring_tanaman_dan_pet_feeder/flutter_application_1/lib/pompa_page.dart#L47)

```dart
print('Error fetching pump status: $e'); // ← Gunakan debugPrint()
```

`print()` bisa menyebabkan log throttling di production. Gunakan `debugPrint()` secara konsisten.

---

### 19. Deprecated API: `withOpacity()`
**File**: Banyak tempat di Flutter app

```dart
accentGreen.withOpacity(0.8) // ← Deprecated di Flutter terbaru
```

Di Flutter 3.27+, `Color.withOpacity()` sudah deprecated. Gunakan `Color.withValues(alpha: 0.8)` sebagai gantinya.

---

### 20. CORS Header Tidak Ada di Semua PHP File
**File**: [api.php](file:///d:/Folder%20Baru%20(3)/monitoring_tanaman_dan_pet_feeder/flutter_application_1/pet_feeder/api.php#L3)

`api.php` tidak memiliki header `Access-Control-Allow-Methods` dan `Access-Control-Allow-Headers`, berbeda dengan `login_api.php`. Ini bisa menyebabkan masalah CORS pada preflight request (OPTIONS) dari Flutter web.

---

## 📊 Ringkasan

| Kategori | Jumlah | Detail |
|----------|--------|--------|
| 🔴 Kritis | 6 | Servo/pompa tabrakan, `last_seen` tidak update, hardcode info, dummy data |
| 🟡 Sedang | 7 | Day matching salah, manual feed stuck, no validation, no auto-refresh pH, IndexedStack overhead, no WiFi reconnect |
| 🟢 Ringan | 7 | MD5 password, SQL injection pattern, unused column, no logout, print vs debugPrint, deprecated API, CORS |

> [!IMPORTANT]
> **Prioritas perbaikan tertinggi**:
> 1. Fix `delay(60000)` di ESP32 — ganti dengan mekanisme non-blocking
> 2. Fix `last_seen` tidak di-update di `ph_api.php`
> 3. Tambahkan locking agar servo tidak bisa dipanggil saat sedang berputar
> 4. Ganti hardcode "Normal", "Optimal", "2j 15m", "2 mnt lalu" dengan data dinamis

Apakah Anda ingin saya memperbaiki masalah-masalah ini? Saya bisa mulai dari yang paling kritis terlebih dahulu.
