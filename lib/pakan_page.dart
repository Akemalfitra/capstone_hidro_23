import 'dart:convert';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

class PakanPage extends StatefulWidget {
  const PakanPage({super.key});

  @override
  State<PakanPage> createState() => _PakanPageState();
}

class _PakanPageState extends State<PakanPage> {
  int _selectedTabIndex = 0;
  bool _isLoadingManual = false;
  bool _isAutoMode = true; // True berarti mode Otomatis aktif

  Future<void> _selectTime(BuildContext context, bool isMorning) async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: isMorning
          ? const TimeOfDay(hour: 8, minute: 0)
          : const TimeOfDay(hour: 16, minute: 0),
    );
    if (picked != null) {
      if (isMorning && picked.period == DayPeriod.pm) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Jadwal pagi harus AM (00:00 - 11:59)'),
            backgroundColor: Colors.redAccent,
          ),
        );
        return;
      }
      if (!isMorning && picked.period == DayPeriod.am) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Jadwal sore harus PM (12:00 - 23:59)'),
            backgroundColor: Colors.redAccent,
          ),
        );
        return;
      }

      final String formattedTime =
          '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
      setState(() {
        if (isMorning) {
          _siangController.text = formattedTime;
        } else {
          _soreController.text = formattedTime;
        }
      });
    }
  }

  DateTime? _lastManualFeedTime;

  Future<void> _beriMakanManual() async {
    if (_lastManualFeedTime != null && DateTime.now().difference(_lastManualFeedTime!).inSeconds < 5) {
      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: const [
              Icon(Icons.warning_amber_rounded, color: Colors.white),
              SizedBox(width: 8),
              Expanded(child: Text('Tunggu 5 detik sebelum memberi pakan lagi!')),
            ],
          ),
          backgroundColor: Colors.orange,
          duration: const Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
      return;
    }
    _lastManualFeedTime = DateTime.now();

    setState(() {
      _isLoadingManual = true;
    });

    final String apiUrl = 'http://localhost/capstone_hidro_23/servo_api.php';

    try {
      final response = await http
          .post(
            Uri.parse(apiUrl),
            headers: {'Content-Type': 'application/json'},
            body: json.encode({'action': 'feed'}),
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).clearSnackBars();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle_outline, color: Colors.white),
                const SizedBox(width: 8),
                const Expanded(child: Text('Pakan berhasil diberikan!')),
              ],
            ),
            backgroundColor: const Color(0xFF00A355), // Green
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        );
      } else {
        if (!mounted) return;
        ScaffoldMessenger.of(context).clearSnackBars();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal (${response.statusCode}): ${response.body}'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } on TimeoutException {
      if (!mounted) return;
      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Jaringan lambat, respon pakan mungkin sedikit tertunda.'),
          backgroundColor: Colors.orange,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.wifi_off, color: Colors.white),
              const SizedBox(width: 8),
              Expanded(child: Text('Ups, koneksi internet terputus: $e')),
            ],
          ),
          backgroundColor: Colors.redAccent,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingManual = false;
        });
      }
    }
  }

  final Color cardColor = const Color(0x33FFFFFF);
  final Color accentGreen = const Color(
    0xFFC6F432,
  ); // Keep for small text/accents
  final Color actionButtonColor = Colors.white;
  final Color actionButtonText = const Color(0xFF113120);
  final Color textLight = const Color(0xB3FFFFFF);

  final TextEditingController _siangController = TextEditingController(
    text: "08:00",
  );
  final TextEditingController _soreController = TextEditingController(
    text: "17:00",
  );

  bool _isLoadingSchedule = false;
  String _activeDays = "0,1,2,3,4,5,6";
  bool _fedMorning = false;
  bool _fedEvening = false;
  Timer? _scheduleTimer;
  Timer? _timeUpdateTimer;

  @override
  void initState() {
    super.initState();
    _fetchSchedule();
    _scheduleTimer = Timer.periodic(const Duration(seconds: 5), (timer) {
      _fetchSchedule(showLoading: false);
    });
    _timeUpdateTimer = Timer.periodic(const Duration(minutes: 1), (timer) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _scheduleTimer?.cancel();
    _timeUpdateTimer?.cancel();
    _siangController.dispose();
    _soreController.dispose();
    super.dispose();
  }

  Future<void> _fetchSchedule({bool showLoading = true}) async {
    if (showLoading) {
      setState(() {
        _isLoadingSchedule = true;
      });
    }
    try {
      final response = await http.get(
        Uri.parse('http://localhost/capstone_hidro_23/api.php'),
      );
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (mounted) {
          setState(() {
            if (data['morning'] != null)
              _siangController.text = data['morning'];
            if (data['evening'] != null) _soreController.text = data['evening'];
            if (data['active_days'] != null) _activeDays = data['active_days'];
            if (data['is_auto'] != null) _isAutoMode = data['is_auto'];
            if (data['fed_morning'] != null) _fedMorning = data['fed_morning'];
            if (data['fed_evening'] != null) _fedEvening = data['fed_evening'];
          });
        }
      }
    } catch (e) {
      debugPrint("Gagal load jadwal: $e");
    } finally {
      if (showLoading && mounted) {
        setState(() {
          _isLoadingSchedule = false;
        });
      }
    }
  }

  Future<void> _simpanJadwal() async {
    // Validasi waktu
    final pagiStr = _siangController.text;
    final soreStr = _soreController.text;
    try {
      final pagiParts = pagiStr.split(':');
      final soreParts = soreStr.split(':');
      final pagiMinutes =
          int.parse(pagiParts[0]) * 60 + int.parse(pagiParts[1]);
      final soreMinutes =
          int.parse(soreParts[0]) * 60 + int.parse(soreParts[1]);

      if (pagiMinutes >= soreMinutes) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Jadwal pagi harus lebih awal dari jadwal sore!'),
            backgroundColor: Colors.redAccent,
          ),
        );
        return;
      }
    } catch (e) {
      debugPrint("Parsing time error: $e");
    }

    setState(() {
      _isLoadingSchedule = true;
    });
    try {
      final response = await http.post(
        Uri.parse('http://localhost/capstone_hidro_23/api.php'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'morning': _siangController.text,
          'evening': _soreController.text,
          'active_days': _activeDays,
        }),
      );
      if (!mounted) return;
      if (response.statusCode == 200) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Jadwal berhasil disimpan!'),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.error_outline, color: Colors.white),
                const SizedBox(width: 8),
                const Expanded(child: Text('Gagal menyimpan jadwal, coba lagi.')),
              ],
            ),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.wifi_off, color: Colors.white),
              const SizedBox(width: 8),
              const Expanded(child: Text('Ups, koneksi terputus saat menyimpan jadwal.')),
            ],
          ),
          backgroundColor: Colors.redAccent,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingSchedule = false;
        });
      }
    }
  }

  Future<void> _setMode(bool isAuto) async {
    setState(() {
      _isAutoMode = isAuto;
    });
    try {
      await http.post(
        Uri.parse('http://localhost/capstone_hidro_23/api.php?action=set_mode'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({'is_auto': isAuto}),
      );
    } catch (e) {
      debugPrint("Gagal update mode: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          colors: [Color(0xFF388659), Color(0xFF113120)],
        ),
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader(),
                const SizedBox(height: 32),
                _buildTabSelector(),
                const SizedBox(height: 24),

                // Tampilan berubah sesuai tab
                if (_selectedTabIndex == 0) _buildTabSiap(),
                if (_selectedTabIndex == 1) ...[
                  _buildTabJadwal(),
                  const SizedBox(height: 32),
                  _buildJadwalPemberian(),
                ],

                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'OTOMATISASI PAKAN',
              style: TextStyle(
                color: accentGreen.withValues(alpha: 0.8),
                fontSize: 12,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.5,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Kontrol Pakan',
              style: TextStyle(
                color: Colors.white,
                fontSize: 28,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildTabSelector() {
    return Container(
      height: 48,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [_buildTabItem('Siap', 0), _buildTabItem('Jadwal Pakan', 1)],
      ),
    );
  }

  Widget _buildTabItem(String title, int index) {
    final isSelected = _selectedTabIndex == index;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() {
            _selectedTabIndex = index;
          });
        },
        child: Container(
          decoration: BoxDecoration(
            color: isSelected
                ? Colors.white.withValues(alpha: 0.15)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: isSelected
                  ? Colors.white
                  : Colors.white.withValues(alpha: 0.6),
              fontSize: 11,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTabSiap() {
    return Column(
      children: [
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.1),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            children: [
              const SizedBox(height: 24),
              const Text(
                'Pakan Hari Ini',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 16),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${_getFeedCount()} kali',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 64,
                      fontWeight: FontWeight.bold,
                      height: 1.0,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Sudah diberi makan hari ini',
                    style: TextStyle(color: textLight, fontSize: 12),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                margin: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 24,
                ),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    Text(
                      'Selanjutnya:',
                      style: TextStyle(color: textLight, fontSize: 12),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      _getNextFeedText(),
                      style: const TextStyle(
                        color: Color(0xFFC6F432),
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.1),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: ElevatedButton(
                        onPressed: () {
                          _setMode(true);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _isAutoMode
                              ? actionButtonColor
                              : Colors.white.withValues(alpha: 0.1),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(24),
                          ),
                          elevation: 0,
                        ),
                        child: Text(
                          'Otomatis',
                          style: TextStyle(
                            color: _isAutoMode
                                ? actionButtonText
                                : Colors.white54,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: ElevatedButton(
                        onPressed: () {
                          if (_isAutoMode) {
                            showDialog(
                              context: context,
                              builder: (BuildContext context) {
                                return AlertDialog(
                                  backgroundColor: const Color(0xFF1A452C), // Hijau tua senada dengan tema
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  title: const Row(
                                    children: [
                                      Icon(Icons.warning_amber_rounded, color: Colors.orangeAccent),
                                      SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          'Beralih ke Manual?',
                                          style: TextStyle(color: Colors.white, fontSize: 18),
                                        ),
                                      ),
                                    ],
                                  ),
                                  content: const Text(
                                    'Jika mode Manual diaktifkan, jadwal pakan otomatis (Pagi & Sore) akan DIABAIKAN sepenuhnya.\n\nApakah Anda yakin?',
                                    style: TextStyle(color: Colors.white70, fontSize: 14),
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () => Navigator.pop(context),
                                      child: const Text('Batal', style: TextStyle(color: Colors.white54)),
                                    ),
                                    ElevatedButton(
                                      onPressed: () {
                                        Navigator.pop(context); // Tutup pop-up
                                        _setMode(false); // Ubah ke manual
                                      },
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: const Color(0xFFC6F432),
                                        foregroundColor: const Color(0xFF113120),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                      ),
                                      child: const Text('Ya, Lanjutkan', style: TextStyle(fontWeight: FontWeight.bold)),
                                    ),
                                  ],
                                );
                              },
                            );
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: !_isAutoMode
                              ? actionButtonColor
                              : Colors.white.withValues(alpha: 0.1),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(24),
                          ),
                          elevation: 0,
                        ),
                        child: Text(
                          'Manual',
                          style: TextStyle(
                            color: !_isAutoMode
                                ? actionButtonText
                                : Colors.white54,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton.icon(
                  onPressed: (_isAutoMode || _isLoadingManual)
                      ? null
                      : _beriMakanManual,
                  icon: _isLoadingManual
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : Icon(
                          Icons.front_hand_outlined,
                          color: _isAutoMode
                              ? Colors.white38
                              : actionButtonText,
                        ),
                  label: Text(
                    _isLoadingManual ? 'Memproses...' : 'Beri Makan Manual',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: _isAutoMode ? Colors.white38 : actionButtonText,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: actionButtonColor,
                    disabledBackgroundColor: actionButtonColor.withValues(
                      alpha: 0.3,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(26),
                    ),
                    elevation: 0,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTabJadwal() {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Atur jadwal pakan',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Icon(Icons.access_time, color: Colors.white),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Pilih waktu pemberian harian',
                style: TextStyle(color: textLight, fontSize: 12),
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Pagi (AM)',
                          style: TextStyle(color: Colors.white, fontSize: 12),
                        ),
                        const SizedBox(height: 8),
                        GestureDetector(
                          onTap: () => _selectTime(context, true),
                          child: Container(
                            height: 48,
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  _siangController.text.isEmpty
                                      ? '08:00'
                                      : _siangController.text,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const Icon(
                                  Icons.access_time,
                                  color: Colors.white,
                                  size: 16,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Sore (PM)',
                          style: TextStyle(color: Colors.white, fontSize: 12),
                        ),
                        const SizedBox(height: 8),
                        GestureDetector(
                          onTap: () => _selectTime(context, false),
                          child: Container(
                            height: 48,
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  _soreController.text.isEmpty
                                      ? '16:00'
                                      : _soreController.text,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const Icon(
                                  Icons.access_time,
                                  color: Colors.white,
                                  size: 16,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: _isLoadingSchedule ? null : _simpanJadwal,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: accentGreen,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                  ),
                  child: _isLoadingSchedule
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : const Text(
                          'Simpan jadwal',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildJadwalPemberian() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Jadwal pemberian',
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            GestureDetector(
              onTap: () {
                setState(() {
                  _selectedTabIndex = 1;
                });
              },
              child: Text(
                'Ubah',
                style: TextStyle(
                  color: textLight.withValues(alpha: 0.7),
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.1),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Pakan Pagi',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    '${_siangController.text.isEmpty ? '08:00' : _siangController.text} WIB',
                    style: TextStyle(color: textLight),
                  ),
                ],
              ),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Divider(color: Colors.white10, height: 1),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Pakan Sore',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    '${_soreController.text.isEmpty ? '16:00' : _soreController.text} WIB',
                    style: TextStyle(color: textLight),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  int _getFeedCount() {
    int count = 0;
    if (_fedMorning) count++;
    if (_fedEvening) count++;
    return count;
  }

  TimeOfDay _parseTime(String time) {
    final parts = time.split(':');
    if (parts.length == 2) {
      return TimeOfDay(
        hour: int.tryParse(parts[0]) ?? 0,
        minute: int.tryParse(parts[1]) ?? 0,
      );
    }
    return const TimeOfDay(hour: 0, minute: 0);
  }

  String _getNextFeedText() {
    final now = TimeOfDay.now();
    final morning = _parseTime(_siangController.text);
    final evening = _parseTime(_soreController.text);

    final nowMin = now.hour * 60 + now.minute;
    final morningMin = morning.hour * 60 + morning.minute;
    final eveningMin = evening.hour * 60 + evening.minute;

    if (!_fedMorning && nowMin < morningMin) {
      return 'Pagi • ${_siangController.text}';
    } else if (!_fedEvening && nowMin < eveningMin) {
      return 'Sore • ${_soreController.text}';
    } else {
      return 'Selesai hari ini';
    }
  }
}
