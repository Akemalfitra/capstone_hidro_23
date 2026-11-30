import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'dart:convert';
import 'dart:async';

class RiwayatPage extends StatefulWidget {
  const RiwayatPage({super.key});

  @override
  State<RiwayatPage> createState() => _RiwayatPageState();
}

class _RiwayatPageState extends State<RiwayatPage> {
  bool _isLoading = true;
  String _selectedFilter = 'all'; // 'all', 'auto', 'manual'
  int _selectedDays = 7; // 7, 14, 30, 0 (all)
  int _totalSessions = 0;
  int _todaySessions = 0;
  List<dynamic> _historyList = [];
  Timer? _refreshTimer;
  bool _showAllHistory = false;

  final String apiUrl =
      'http://localhost/capstone_hidro_23/api.php?action=feed_history';

  final Color bgColor = const Color(0xFF113120);
  final Color cardColor = const Color(0x33FFFFFF); // Frosted gray-green (20% white)
  final Color accentGreen = const Color(0xFFC6F432); // Lime Green
  final Color textLight = const Color(0xB3FFFFFF);

  @override
  void initState() {
    super.initState();
    _fetchHistory();
    _refreshTimer = Timer.periodic(const Duration(seconds: 5), (timer) {
      _fetchHistory();
    });
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  Future<void> _fetchHistory() async {
    try {
      final response = await http
          .get(Uri.parse('$apiUrl&filter=$_selectedFilter&days=$_selectedDays'))
          .timeout(const Duration(seconds: 15));
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (mounted) {
          setState(() {
            _totalSessions = data['total_sessions'] ?? 0;
            _todaySessions = data['today_sessions'] ?? 0;
            _historyList = data['history'] ?? [];
            _isLoading = false;
          });
        }
      }
    } catch (e) {
      debugPrint("Error fetching history: $e");
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _onFilterChanged(String filter) {
    setState(() {
      _selectedFilter = filter;
      _isLoading = true;
    });
    _fetchHistory();
  }

  void _onDaysChanged(int days) {
    setState(() {
      _selectedDays = days;
      _isLoading = true;
    });
    _fetchHistory();
  }

  String _formatDate(String datetimeStr) {
    try {
      DateTime dt = DateTime.parse(datetimeStr).toLocal();
      DateTime now = DateTime.now();
      String datePart = "";

      if (dt.year == now.year && dt.month == now.month && dt.day == now.day) {
        datePart = "Hari ini";
      } else if (dt.year == now.year &&
          dt.month == now.month &&
          dt.day == now.day - 1) {
        datePart = "Kemarin";
      } else {
        const months = [
          'Jan',
          'Feb',
          'Mar',
          'Apr',
          'Mei',
          'Jun',
          'Jul',
          'Agu',
          'Sep',
          'Okt',
          'Nov',
          'Des',
        ];
        datePart = "${dt.day} ${months[dt.month - 1]} ${dt.year}";
      }

      String dateFullStr =
          "$datePart - ${dt.day.toString().padLeft(2, '0')} ${_getShortMonth(dt.month)} ${dt.year}";
      if (datePart == "Hari ini" || datePart == "Kemarin") {
        return dateFullStr;
      }
      return datePart;
    } catch (e) {
      return datetimeStr;
    }
  }

  String _getShortMonth(int month) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];
    return months[month - 1];
  }

  String _formatTime(String datetimeStr) {
    try {
      DateTime dt = DateTime.parse(datetimeStr).toLocal();
      return "${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')} WIB";
    } catch (e) {
      return "";
    }
  }

  String _getFeedTitle(String type) {
    if (type == 'morning') return 'Pakan Pagi';
    if (type == 'evening') return 'Pakan Sore';
    if (type == 'manual') return 'Pemberian manual';
    return 'Pakan';
  }

  String _getFeedMode(String type) {
    if (type == 'manual') return 'Manual';
    return 'Otomatis';
  }

  @override
  Widget build(BuildContext context) {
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
              _buildHeader(),
              const SizedBox(height: 24),
              _buildStatsCard(),
              const SizedBox(height: 24),
              _buildHistoryCard(),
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
              'Riwayat Pakan',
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

  Widget _buildStatsCard() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'AKTIVITAS PAKAN',
                    style: TextStyle(
                      color: accentGreen,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Catatan pemberian',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: accentGreen.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.set_meal, color: accentGreen, size: 20),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$_totalSessions',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      'Sesi tercatat',
                      style: TextStyle(color: textLight, fontSize: 12),
                    ),
                  ],
                ),
              ),

            ],
          ),
          const SizedBox(height: 20),
          Container(
            height: 6,
            width: double.infinity,
            decoration: BoxDecoration(
              color: accentGreen,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryCard() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'AKTIVITAS TERKINI',
                      style: TextStyle(
                        color: accentGreen,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.2,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Riwayat pemberian pakan',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              PopupMenuButton<int>(
                initialValue: _selectedDays,
                onSelected: _onDaysChanged,
                color: const Color(0xFF113120),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                itemBuilder: (context) => [
                  const PopupMenuItem(
                    value: 7,
                    child: Text(
                      '7 hari',
                      style: TextStyle(color: Colors.white),
                    ),
                  ),
                  const PopupMenuItem(
                    value: 14,
                    child: Text(
                      '14 hari',
                      style: TextStyle(color: Colors.white),
                    ),
                  ),
                  const PopupMenuItem(
                    value: 30,
                    child: Text(
                      '30 hari',
                      style: TextStyle(color: Colors.white),
                    ),
                  ),
                  const PopupMenuItem(
                    value: 0,
                    child: Text('Semua', style: TextStyle(color: Colors.white)),
                  ),
                ],
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Text(
                        _selectedDays == 0 ? 'Semua' : '$_selectedDays hari',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(
                        Icons.keyboard_arrow_down,
                        color: Colors.white,
                        size: 16,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              _buildFilterChip('Semua', 'all'),
              const SizedBox(width: 8),
              _buildFilterChip('Otomatis', 'auto'),
              const SizedBox(width: 8),
              _buildFilterChip('Manual', 'manual'),
            ],
          ),
          const SizedBox(height: 24),
          _isLoading
              ? const Center(
                  child: CircularProgressIndicator(color: Color(0xFFC6F432)),
                )
              : _historyList.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Text(
                      'Belum ada riwayat pakan.',
                      style: TextStyle(color: textLight),
                    ),
                  ),
                )
              : ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _showAllHistory
                      ? _historyList.length
                      : (_historyList.length > 5 ? 5 : _historyList.length),
                  separatorBuilder: (context, index) => Divider(
                    color: Colors.white.withValues(alpha: 0.1),
                    height: 32,
                  ),
                  itemBuilder: (context, index) {
                    final item = _historyList[index];
                    return _buildHistoryItem(item);
                  },
                ),
          const SizedBox(height: 24),
          if (_historyList.length > 5)
            GestureDetector(
              onTap: () {
                setState(() {
                  _showAllHistory = !_showAllHistory;
                });
              },
              child: Row(
                children: [
                  Text(
                    _showAllHistory ? 'Sembunyikan riwayat' : 'Lihat semua riwayat',
                    style: TextStyle(
                      color: accentGreen,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    _showAllHistory ? Icons.keyboard_arrow_up : Icons.arrow_forward_ios,
                    color: accentGreen,
                    size: _showAllHistory ? 16 : 10,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label, String value) {
    bool isSelected = _selectedFilter == value;
    return GestureDetector(
      onTap: () => _onFilterChanged(value),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? accentGreen : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected
                ? accentGreen
                : Colors.white.withValues(alpha: 0.2),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? bgColor : Colors.white,
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      ),
    );
  }

  Widget _buildHistoryItem(Map<String, dynamic> item) {
    String type = item['feed_type'] ?? '';
    String title = _getFeedTitle(type);
    String dateStr = _formatDate(item['created_at']);
    String timeStr = _formatTime(item['created_at']);
    String modeStr = _getFeedMode(type);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(Icons.restaurant, color: Colors.white70, size: 20),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(dateStr, style: TextStyle(color: textLight, fontSize: 12)),
              const SizedBox(height: 4),
              Row(
                children: [
                  Icon(Icons.access_time, color: textLight, size: 12),
                  const SizedBox(width: 4),
                  Text(
                    '$timeStr · $modeStr',
                    style: TextStyle(color: textLight, fontSize: 12),
                  ),
                ],
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.green.withValues(alpha: 0.2),
            borderRadius: BorderRadius.circular(8),
          ),
          child: const Text(
            'Berhasil',
            style: TextStyle(
              color: Colors.green,
              fontSize: 10,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }
}
