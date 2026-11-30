# Arsitektur Sistem Pet Feeder

Sistem *Smart Pet Feeder* Anda menggunakan arsitektur **Client-Server** dengan tipe **Polling**. Artinya, Aplikasi (Flutter) dan Alat (ESP32) tidak berkomunikasi secara langsung, melainkan menggunakan perantara berupa **Web Server (PHP & MySQL)**. 

Berikut adalah diagram aliran data secara umum:

```mermaid
sequenceDiagram
    participant App as Aplikasi (Flutter)
    participant Server as Web Server (api.php)
    participant ESP32 as Alat (ESP32)

    Note over App, ESP32: Skenario 1: Menyimpan Jadwal
    App->>Server: HTTP POST (Jadwal Baru)
    Server-->>Server: Simpan ke MySQL
    Server-->>App: Response (Sukses)

    Note over App, ESP32: Skenario 2: ESP32 Membaca Jadwal
    loop Setiap 1 Menit
        ESP32->>Server: HTTP GET (Minta Jadwal)
        Server-->>ESP32: Response (JSON Jadwal & Status)
        ESP32-->>ESP32: Bandingkan Waktu, Putar Servo (Jika Waktunya)
        ESP32->>Server: HTTP POST (Lapor Sudah Makan)
    end

    Note over App, ESP32: Skenario 3: Pakan Manual
    App->>Server: HTTP POST (servo_api.php?action=manual)
    Server-->>Server: Simpan Status "Manual=1" (txt)
    loop Setiap 2 Detik
        ESP32->>Server: HTTP GET (Cek Status Manual)
        Server-->>ESP32: Response (Manual=1)
        ESP32-->>ESP32: Putar Servo!
        ESP32->>Server: HTTP POST (Reset Manual=0)
    end
```

---

## 1. Peran Masing-Masing Komponen

### A. Web Server & Database (XAMPP / PHP / MySQL)
Berperan sebagai **"Buku Catatan Pusat"** (Penengah). 
Karena HP Anda (Flutter) dan ESP32 tidak tahu letak satu sama lain di jaringan, keduanya harus janjian untuk melihat dan menulis di satu buku catatan yang sama, yaitu Web Server Anda (di alamat IP `192.168.1.7`).

- **File `api.php`**: Berfungsi sebagai pintu masuk utama. Jika ada yang mengirim format `GET`, ia akan membagikan data dari database. Jika ada yang mengirim format `POST`, ia akan memperbarui data di database.
- **File `servo_api.php`**: Khusus digunakan sebagai sakelar cepat untuk instruksi "Makan Manual Sekarang". 

### B. Aplikasi HP (Flutter)
Berperan sebagai **"Remote Control"**.
Aplikasi Anda sebenarnya sangat "buta" terhadap kondisi ESP32. Aplikasi hanya bertugas:
- **Menarik Data**: Membaca catatan di `api.php` untuk ditampilkan di layar (jam pagi, jam sore, hari apa saja).
- **Mengirim Perintah**: Ketika Anda klik "Simpan Jadwal" atau "Beri Pakan", Flutter mengirimkan data tersebut (HTTP POST) ke server PHP. Setelah terkirim ke PHP, tugas Flutter selesai. Flutter tidak peduli apakah ESP32 merespons atau tidak.

### C. Alat Pakan (NodeMCU ESP32)
Berperan sebagai **"Pekerja Lapangan"**.
ESP32 menggunakan metode yang disebut **Polling** (bertanya berulang-ulang). ESP32 tidak bisa ditelepon secara tiba-tiba oleh aplikasi Anda. Sebaliknya, ESP32 yang harus rajin-rajin mengecek ke server:
- **Tanya Jadwal (Tiap 1 Menit)**: Tiap kali detik menyentuh `00`, ESP32 menelepon `api.php` ("Hei Server, apa jadwal hari ini?"). Server menjawab dengan data JSON. ESP32 kemudian mencocokkannya dengan jam di mesinnya. Jika cocok, servo bergerak.
- **Tanya Pakan Manual (Tiap 2 Detik)**: Khusus untuk fitur Pakan Manual, ESP32 mengecek `servo_api.php` setiap 2 detik secara terus-menerus. Jika Server menjawab "Ya, tombol manual baru saja ditekan (Manual=1)", maka servo langsung bergerak.

---

## 2. Cara Kerja Mode "Otomatis" vs "Manual" (Yang Baru Ditambahkan)

Pada fitur yang baru kita kerjakan, begini cara aplikasinya berkomunikasi:

1. Anda menekan tombol **"Manual"** di aplikasi Flutter.
2. Flutter diam-diam menelepon Server: `http://192.168.1.7/pet_feeder/api.php?action=set_mode` dengan membawa pesan `{"is_auto": false}`.
3. PHP Server menerima telepon tersebut, lalu masuk ke Database MySQL, mencari kolom `is_auto`, dan mengganti angkanya menjadi `0` (False).
4. Satu menit kemudian, **ESP32** melakukan rutinitasnya bertanya ke Server. 
5. Server menjawab, "Ini jadwalmu, oh ya, ada pesan tambahan: `is_auto` sekarang bernilai `false`".
6. Di dalam otak ESP32 (di `esp32_feeder.ino`), ia langsung membaca instruksi itu:
   ```cpp
   if (!isAuto) {
       lcd.print("Mode MANUAL");
       // Lewati semua logika pemutaran otomatis berdasarkan jam
   }
   ```
7. Hasilnya: ESP32 diam dan mengabaikan jadwal waktu, murni karena mendapat catatan dari server.

---

> [!TIP]
> **Kenapa pakai Server penengah, bukan langsung konek Bluetooth/WiFi HP ke ESP32?**
> Karena dengan menggunakan Server (PHP/XAMPP), sistem ini bisa di-*upgrade* menjadi online (Bisa dikendalikan dari jarak jauh saat Anda tidak di rumah) asalkan server PHP-nya di-hosting di internet (Hosting sungguhan atau via Ngrok). Jika memakai koneksi langsung, jangkauannya terbatas.
