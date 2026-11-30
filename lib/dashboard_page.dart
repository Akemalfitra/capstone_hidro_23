import 'dart:convert';
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:http/http.dart' as http;

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  bool _isPumpOn = false;
  final String relayApiUrl = 'http://localhost/capstone_hidro_23/relay_api.php';

  double _currentPh = 7.2;
  Timer? _dashboardTimer;

  String _morningTime = "08:00";
  String _eveningTime = "17:00";
  bool _fedMorning = false;
  bool _fedEvening = false;
  bool _isEsp32Online = false;
  String _lastSeen = "";

  @override
  void initState() {
    super.initState();
    _fetchPumpStatus();
    _fetchDashboardData();
    _dashboardTimer = Timer.periodic(
      const Duration(seconds: 5),
      (timer) => _fetchDashboardData(),
    );
  }

  @override
  void dispose() {
    _dashboardTimer?.cancel();
    super.dispose();
  }

  Future<void> _fetchDashboardData() async {
    try {
      final phResponse = await http
          .get(Uri.parse('http://localhost/capstone_hidro_23/ph_api.php'))
          .timeout(const Duration(seconds: 15));
      if (phResponse.statusCode == 200) {
        final data = json.decode(phResponse.body);
        if (mounted) {
          setState(() {
            _currentPh = (data['ph'] != null)
                ? double.parse(data['ph'].toString())
                : _currentPh;
            if (data['is_online'] != null) {
              _isEsp32Online = data['is_online'];
            }
            if (data['last_seen'] != null) {
              _lastSeen = data['last_seen'];
            }
          });
        }
      }

      await _fetchPumpStatus();

      final scheduleResponse = await http
          .get(Uri.parse('http://localhost/capstone_hidro_23/api.php'))
          .timeout(const Duration(seconds: 15));
      if (scheduleResponse.statusCode == 200) {
        final data = json.decode(scheduleResponse.body);
        if (mounted) {
          setState(() {
            if (data['morning'] != null) _morningTime = data['morning'];
            if (data['evening'] != null) _eveningTime = data['evening'];
            if (data['fed_morning'] != null) _fedMorning = data['fed_morning'];
            if (data['fed_evening'] != null) _fedEvening = data['fed_evening'];
          });
        }
      }
    } catch (e) {
      debugPrint('Error fetching data on dashboard: $e');
      if (mounted) {
        setState(() {
          _isEsp32Online = false;
        });
      }
    }
  }

  Color _getPhColor(double ph) {
    int phInt = ph.round();
    switch (phInt) {
      case 0:
        return const Color(0xFFED1C24);
      case 1:
        return const Color(0xFFF26522);
      case 2:
        return const Color(0xFFF7941D);
      case 3:
        return const Color(0xFFFABC0F);
      case 4:
        return const Color(0xFFFEE101);
      case 5:
        return const Color(0xFFD9E021);
      case 6:
        return const Color(0xFF8CC63F);
      case 7:
        return const Color(0xFF39B54A); // Netral
      case 8:
        return const Color(0xFF00A651);
      case 9:
        return const Color(0xFF00A99D);
      case 10:
        return const Color(0xFF00AEEF);
      case 11:
        return const Color(0xFF0072BC);
      case 12:
        return const Color(0xFF2E3192);
      case 13:
        return const Color(0xFF662D91);
      case 14:
        return const Color(0xFF92278F);
      default:
        return const Color(0xFF39B54A); // Default green
    }
  }

  Future<void> _fetchPumpStatus() async {
    try {
      final response = await http
          .get(Uri.parse(relayApiUrl))
          .timeout(const Duration(seconds: 15));
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (mounted) {
          setState(() {
            _isPumpOn = data['pump_status'] ?? false;
          });
        }
      }
    } catch (e) {
      debugPrint('Error fetching pump status: $e');
    } finally {
      // Selesai
    }
  }

  String _getRelativeTime(String lastSeenStr) {
    if (lastSeenStr.isEmpty) return "Belum ada data";
    try {
      DateTime lastSeen = DateTime.parse(lastSeenStr);
      Duration diff = DateTime.now().difference(lastSeen);
      if (diff.inSeconds < 60) return "Beberapa detik yang lalu";
      if (diff.inMinutes < 60) return "${diff.inMinutes} menit yang lalu";
      if (diff.inHours < 24) return "${diff.inHours} jam yang lalu";
      return "${diff.inDays} hari yang lalu";
    } catch (e) {
      return "Waktu tidak valid";
    }
  }

  String _getPhStatus(double ph) {
    if (ph >= 6.5 && ph <= 8.5) return "Normal";
    return "Peringatan";
  }

  Future<void> _togglePump(bool value) async {
    setState(() {
      _isPumpOn = value;
    });

    try {
      final response = await http
          .post(
            Uri.parse(relayApiUrl),
            headers: {'Content-Type': 'application/json'},
            body: json.encode({'pump_status': value}),
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode != 200) {
        if (mounted) {
          setState(() {
            _isPumpOn = !value;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  const Icon(Icons.error_outline, color: Colors.white),
                  const SizedBox(width: 8),
                  const Expanded(child: Text('Gagal menyalakan pompa air')),
                ],
              ),
              backgroundColor: Colors.redAccent,
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          );
        }
      }
    } catch (e) {
      debugPrint('Error toggling pump: $e');
      if (mounted) {
        setState(() {
          _isPumpOn = !value;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.wifi_off, color: Colors.white),
                const SizedBox(width: 8),
                const Expanded(child: Text('Koneksi terputus, periksa internet Anda')),
              ],
            ),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    const Color cardColor = Color(0x33FFFFFF); // Frosted gray-green (20% white)
    const Color accentGreen = Color(0xFFC6F432); // Lime Green neon
    const Color actionButtonColor =
        Colors.white; // Warna putih bersih untuk kesan elegan & modern
    const Color actionButtonText = Color(
      0xFF113120,
    ); // Teks hijau gelap untuk kontras
    const Color textLight = Color(0xB3FFFFFF); // Abu-abu muda (70% white)

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF388659), // Hijau terang di atas
            Color(0xFF113120), // Hijau gelap di bawah
          ],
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
                // Header
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'SMART AQUAPONICS',
                          style: TextStyle(
                            color: accentGreen.withValues(alpha: 0.8),
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1.5,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Beranda',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 28,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 32),

                // Kondisi Kolam Card (pH)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: cardColor,
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.1),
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
                            'Kondisi kolam',
                            style: TextStyle(color: textLight, fontSize: 14),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    color: _isEsp32Online
                                        ? const Color(0xFFC6F432)
                                        : Colors.redAccent,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  _isEsp32Online ? 'Online' : 'Offline',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 32),

                      // Circular pH Indicator
                      Stack(
                        alignment: Alignment.center,
                        children: [
                          Container(
                            width: 240.w, // Diperbesar dan responsive
                            height: 240.w,
                            child: CustomPaint(
                              painter: GradientCircularProgressPainter(
                                progress: (_currentPh / 14.0).clamp(0.0, 1.0),
                                trackColor: const Color(
                                  0xFFF0F2F5,
                                ), // Putih keabu-abuan
                                gradientColors: [
                                  _getPhColor(_currentPh),
                                  _getPhColor(_currentPh),
                                ],
                                strokeWidth: 24.w,
                              ),
                              child: Center(
                                child: Container(
                                  width: 168.w, // Disesuaikan dengan pembesaran lingkaran
                                  height: 168.w,
                                  decoration: const BoxDecoration(
                                    color: Color(0xFF205C3B), // Hijau lebih terang (tidak terlalu gelap)
                                    shape: BoxShape.circle,
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black26,
                                        blurRadius: 15,
                                        spreadRadius: 2,
                                      ),
                                    ],
                                  ),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        _currentPh.toStringAsFixed(1),
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 48,
                                          fontWeight: FontWeight.bold,
                                          height: 1.0,
                                        ),
                                      ),
                                      Text(
                                        'Tingkat PH',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      SizedBox(height: 8),
                                      Text(
                                        _getPhStatus(_currentPh),
                                        style: TextStyle(
                                          color: Color(0xB3FFFFFF),
                                          fontSize: 14,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 32),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Terakhir diperbarui ${_getRelativeTime(_lastSeen)}',
                          style: const TextStyle(
                            color: textLight,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 32),

                // Status Kolam Header
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Status kolam',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      'Kontrol langsung',
                      style: TextStyle(
                        color: textLight.withValues(alpha: 0.7),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Pompa Air Card
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: cardColor,
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.1),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Status pompa air',
                            style: TextStyle(
                              color: textLight,
                              fontSize: 12,
                            ),
                          ),
                            SizedBox(height: 4),
                            Text(
                              'Pompa air',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            SizedBox(height: 4),
                            Text(
                              'Relay 2 channel',
                              style: TextStyle(color: textLight, fontSize: 12),
                            ),
                          ],
                        ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          // Custom Toggle Switch
                          Material(
                            color: Colors.transparent,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(20),
                              onTap: () {
                                debugPrint(
                                  'Toggle clicked! isPumpOn: $_isPumpOn',
                                );
                                _togglePump(!_isPumpOn);
                              },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                width: 64,
                                height: 32,
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(
                                  color: _isPumpOn
                                      ? actionButtonColor
                                      : Colors.white.withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Stack(
                                  children: [
                                    Align(
                                      alignment: _isPumpOn
                                          ? Alignment.centerLeft
                                          : Alignment.centerRight,
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                        ),
                                        child: Text(
                                          _isPumpOn ? 'ON' : 'OFF',
                                          style: TextStyle(
                                            color: _isPumpOn
                                                ? actionButtonText
                                                : textLight,
                                            fontSize: 10,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    ),
                                    AnimatedAlign(
                                      duration: const Duration(
                                        milliseconds: 200,
                                      ),
                                      curve: Curves.easeInOut,
                                      alignment: _isPumpOn
                                          ? Alignment.centerRight
                                          : Alignment.centerLeft,
                                      child: Container(
                                        width: 24,
                                        height: 24,
                                        decoration: BoxDecoration(
                                          color: _isPumpOn
                                              ? actionButtonText
                                              : Colors.white,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Aliran normal',
                            style: TextStyle(color: textLight, fontSize: 12),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Pakan Hari ini Card
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: cardColor,
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.1),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      const Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Ringkasan pakan hari ini',
                                style: TextStyle(
                                  color: textLight,
                                  fontSize: 12,
                                ),
                              ),
                              SizedBox(height: 4),
                              Text(
                                'Jadwal Pemberian',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                          Icon(
                            Icons.set_meal_outlined,
                            color: Colors.white,
                            size: 28,
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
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
                            '$_morningTime WIB',
                            style: const TextStyle(color: textLight),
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
                            '$_eveningTime WIB',
                            style: const TextStyle(color: textLight),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class GradientCircularProgressPainter extends CustomPainter {
  final double progress;
  final Color trackColor;
  final List<Color> gradientColors;
  final double strokeWidth;

  GradientCircularProgressPainter({
    required this.progress,
    required this.trackColor,
    required this.gradientColors,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);

    // 0. Lingkaran terluar bewarna abu (Outer gray circle)
    final outerRadius = size.width / 2;
    final outerPaint = Paint()
      ..color = const Color(0xFFE5E7EB)
          .withValues(alpha: 0.3) // Lebih solid agar lebih terlihat
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, outerRadius, outerPaint);

    // Radius track diperkecil agar lingkaran abu-abu terlihat lebih tebal sebagai border
    final padding =
        24.0; // Ditingkatkan dari 12.0 ke 24.0 agar border abu-abu lebih tebal
    final radius = (size.width - strokeWidth - padding) / 2;

    // 1. Draw background track (White)
    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawCircle(center, radius, trackPaint);

    final rect = Rect.fromCircle(center: center, radius: radius);
    final startAngle = -math.pi / 2;
    final sweepAngle = 2 * math.pi * progress;

    // 2. Draw subtle shadow for the progress arc
    final shadowPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.15)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap
          .butt // Dibuat datar
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    canvas.drawArc(rect, startAngle, sweepAngle, false, shadowPaint);

    // 3. Draw gradient progress arc
    final sweepGradient = SweepGradient(
      colors: gradientColors,
      stops: const [
        0.0,
        1.0,
      ], // Fix: Harus sama panjang dengan jumlah warna (2)
      startAngle: 0.0,
      endAngle: 2 * math.pi,
      transform: const GradientRotation(-math.pi / 2),
    );

    final progressPaint = Paint()
      ..shader = sweepGradient.createShader(rect)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.butt; // Dibuat datar

    canvas.drawArc(rect, startAngle, sweepAngle, false, progressPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
