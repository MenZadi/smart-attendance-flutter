import 'dart:async';
import 'dart:ui' show FontFeature;

import 'package:geolocator/geolocator.dart';
import 'package:material_ui/material_ui.dart';

import 'api_service.dart';
import 'device_security.dart';
import 'qr_scan_page.dart';
import 'ui_parts.dart';

class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    required this.user,
    required this.onSeeRecap,
    required this.onChanged,
  });

  final Map<String, dynamic> user;
  final VoidCallback onSeeRecap;
  final VoidCallback onChanged;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  Timer? _timer;
  DateTime _now = DateTime.now();

  bool _loading = true;
  bool _locating = false;
  String? _busyType;

  List<Map<String, dynamic>> _records = [];
  double? _officeLat;
  double? _officeLng;
  int _radius = 100;
  double? _distance;
  String? _locationError;

  Map<String, dynamic> _summary = {};
  List<Map<String, dynamic>> _days = [];
  Map<String, dynamic>? _schedule;

  bool get _busy => _busyType != null;
  bool get _hasMasuk => _records.any((r) => r['type'] == 'masuk');
  bool get _hasPulang => _records.any((r) => r['type'] == 'pulang');
  bool get _inRange => _distance != null && _distance! <= _radius;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
    _init();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String? _timeOf(String type) {
    for (final r in _records) {
      if (r['type'] == type) {
        final t = r['time']?.toString() ?? '';
        return t.length >= 5 ? t.substring(0, 5) : t;
      }
    }
    return null;
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
      );
  }

  Future<void> _init() async {
    await Future.wait([_loadToday(), _loadMonth()]);
    await _refreshLocation();
  }

  Future<void> _loadToday() async {
    try {
      final data = await ApiService.today();
      final office = data['office'] as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        _records = (data['records'] as List)
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
        _officeLat = (office['latitude'] as num).toDouble();
        _officeLng = (office['longitude'] as num).toDouble();
        _radius = (office['radius'] as num).toInt();
      });
    } on ApiException catch (e) {
      _toast(e.message);
    } catch (_) {
      _toast('Tidak dapat terhubung ke server.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadMonth() async {
    try {
      final now = DateTime.now();
      final data = await ApiService.history('${now.year}-${two(now.month)}');
      if (!mounted) return;
      setState(() {
        _summary = Map<String, dynamic>.from(data['summary'] as Map);
        _days = (data['days'] as List)
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
        _schedule = Map<String, dynamic>.from(data['schedule'] as Map);
      });
    } catch (_) {
    }
  }

  Future<Position> _getPosition() async {
    final enabled = await Geolocator.isLocationServiceEnabled();
    if (!enabled) {
      throw ApiException('GPS tidak aktif. Aktifkan lokasi di pengaturan HP.');
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied) {
      throw ApiException('Izin lokasi ditolak.');
    }
    if (permission == LocationPermission.deniedForever) {
      throw ApiException(
        'Izin lokasi diblokir. Aktifkan lewat Pengaturan aplikasi.',
      );
    }

    return Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 20),
      ),
    );
  }

  Future<void> _refreshLocation() async {
    if (_officeLat == null || _officeLng == null) return;
    setState(() => _locating = true);
    try {
      final pos = await _getPosition();
      if (!mounted) return;
      setState(() {
        _distance = Geolocator.distanceBetween(
          pos.latitude,
          pos.longitude,
          _officeLat!,
          _officeLng!,
        );
        _locationError = null;
      });
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _distance = null;
          _locationError = e.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _distance = null;
          _locationError = 'Gagal membaca lokasi. Coba di area terbuka.';
        });
      }
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _absen(String type) async {
    final qr = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const QrScanPage()),
    );
    if (qr == null || !mounted) return;

    setState(() => _busyType = type);
    try {
      final pos = await _getPosition();
      final flags = await DeviceFlags.collect();
      final res = await ApiService.submitAttendance(type, pos, flags, qr);
      _toast(res['message']?.toString() ?? 'Absen berhasil.');
      await Future.wait([_loadToday(), _loadMonth()]);
      await _refreshLocation();
      widget.onChanged();
    } on ApiException catch (e) {
      _toast(e.message);
    } on TimeoutException {
      _toast('Gagal mendapatkan lokasi. Coba di area terbuka.');
    } catch (e) {
      _toast('Gagal: $e');
    } finally {
      if (mounted) setState(() => _busyType = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return Material(
      color: kPageBg,
      child: RefreshIndicator(
        onRefresh: _init,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          children: [
            _header(colors, text),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _todayPanel(colors, text),
                  const SizedBox(height: 12),
                  _locationPanel(colors, text),
                  const SizedBox(height: 16),
                  _actionButtons(),
                  const SizedBox(height: 28),
                  SectionLabel(
                    'Rekap Bulan Ini',
                    action: 'Lihat semua',
                    onAction: widget.onSeeRecap,
                  ),
                  const SizedBox(height: 10),
                  _monthStats(colors, text),
                  const SizedBox(height: 28),
                  const SectionLabel('Aktivitas Terakhir'),
                  const SizedBox(height: 10),
                  _recentActivity(colors, text),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _header(ColorScheme colors, TextTheme text) {
    final name = widget.user['name']?.toString() ?? '-';
    final nip = widget.user['nip']?.toString() ?? '-';
    final unit = widget.user['unit_kerja']?.toString() ?? '-';
    final top = MediaQuery.of(context).padding.top;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(20, top + 18, 20, 22),
      decoration: BoxDecoration(
        color: colors.primary,
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(16)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'KEJAKSAAN NEGERI DEPOK',
                  style: text.labelSmall?.copyWith(
                    color: Colors.white70,
                    letterSpacing: 0.8,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Selamat datang,',
                  style: text.bodyMedium?.copyWith(color: Colors.white70),
                ),
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.headlineSmall?.copyWith(
                    color: colors.onPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '$unit  |  NIP $nip',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodySmall?.copyWith(color: Colors.white70),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          CircleAvatar(
            radius: 22,
            backgroundColor: Colors.white,
            child: Text(
              initialsOf(name),
              style: TextStyle(
                color: colors.primary,
                fontWeight: FontWeight.w700,
                fontSize: 15,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _todayPanel(ColorScheme colors, TextTheme text) {
    final clock =
        '${two(_now.hour)}:${two(_now.minute)}:${two(_now.second)}';
    final date =
        '${kHari[_now.weekday - 1]}, ${_now.day} ${kBulan[_now.month - 1]} ${_now.year}';

    String stateLabel;
    if (_loading) {
      stateLabel = 'Memuat...';
    } else if (!_hasMasuk) {
      stateLabel = 'Belum absen';
    } else if (!_hasPulang) {
      stateLabel = 'Sedang bekerja';
    } else {
      stateLabel = 'Selesai';
    }

    final schedule = _schedule == null
        ? null
        : 'Jam kerja ${_schedule!['start']} - ${_schedule!['end']}';

    Widget cell(String label, String value) {
      return Expanded(
        child: Column(
          children: [
            Text(
              label,
              style: text.bodySmall?.copyWith(color: colors.onSurfaceVariant),
            ),
            const SizedBox(height: 2),
            Text(
              value,
              style: text.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      );
    }

    return Panel(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        date,
                        style: text.bodyMedium
                            ?.copyWith(color: colors.onSurfaceVariant),
                      ),
                    ),
                    Text(
                      stateLabel,
                      style: text.bodyMedium?.copyWith(
                        color: colors.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  clock,
                  style: text.displaySmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                if (schedule != null)
                  Text(
                    schedule,
                    style: text.bodySmall
                        ?.copyWith(color: colors.onSurfaceVariant),
                  ),
              ],
            ),
          ),
          Divider(height: 1, color: colors.outlineVariant),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: IntrinsicHeight(
              child: Row(
                children: [
                  cell('Masuk', _timeOf('masuk') ?? '--:--'),
                  VerticalDivider(width: 1, color: colors.outlineVariant),
                  cell('Pulang', _timeOf('pulang') ?? '--:--'),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _locationPanel(ColorScheme colors, TextTheme text) {
    final hasError = _locationError != null;
    final outside = _distance != null && !_inRange;

    String title;
    String subtitle;
    Color dot;
    if (_locating) {
      title = 'Memeriksa lokasi...';
      subtitle = 'Mohon tunggu sebentar';
      dot = colors.outline;
    } else if (hasError) {
      title = 'Lokasi tidak tersedia';
      subtitle = _locationError!;
      dot = colors.error;
    } else if (_distance == null) {
      title = 'Lokasi belum diperiksa';
      subtitle = 'Tekan Perbarui untuk memeriksa lokasi';
      dot = colors.outline;
    } else {
      title = outside ? 'Di luar area absen' : 'Di dalam area absen';
      subtitle = 'Jarak ke kantor ${_distance!.round()} m (maks. $_radius m)';
      dot = outside ? colors.error : colors.primary;
    }

    return Panel(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
      child: Row(
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 1),
                Text(
                  subtitle,
                  style: text.bodySmall
                      ?.copyWith(color: colors.onSurfaceVariant),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: _locating ? null : _refreshLocation,
            child: const Text('Perbarui'),
          ),
        ],
      ),
    );
  }

  Widget _actionButtons() {
    final canMasuk = !_busy && !_loading && !_hasMasuk;
    final canPulang = !_busy && !_loading && _hasMasuk && !_hasPulang;
    final shape =
    RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));
    const spinner = SizedBox(
      width: 18,
      height: 18,
      child: CircularProgressIndicator(strokeWidth: 2.5),
    );

    return Row(
      children: [
        Expanded(
          child: FilledButton.icon(
            onPressed: canMasuk ? () => _absen('masuk') : null,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
              shape: shape,
            ),
            icon: _busyType == 'masuk' ? spinner : const Icon(Icons.login),
            label: const Text('Absen Masuk'),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: canPulang ? () => _absen('pulang') : null,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
              shape: shape,
            ),
            icon: _busyType == 'pulang' ? spinner : const Icon(Icons.logout),
            label: const Text('Absen Pulang'),
          ),
        ),
      ],
    );
  }

  Widget _monthStats(ColorScheme colors, TextTheme text) {
    int val(String key) => (_summary[key] as num?)?.toInt() ?? 0;

    Widget cell(String label, int value, {Color? color}) {
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Column(
            children: [
              Text(
                '$value',
                style: text.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                style:
                text.bodySmall?.copyWith(color: colors.onSurfaceVariant),
              ),
            ],
          ),
        ),
      );
    }

    return Panel(
      child: IntrinsicHeight(
        child: Row(
          children: [
            cell('Hadir', val('hadir')),
            VerticalDivider(width: 1, color: colors.outlineVariant),
            cell('Tepat waktu', val('tepat_waktu')),
            VerticalDivider(width: 1, color: colors.outlineVariant),
            cell(
              'Terlambat',
              val('terlambat'),
              color: val('terlambat') > 0 ? kLateColor : null,
            ),
          ],
        ),
      ),
    );
  }

  Widget _recentActivity(ColorScheme colors, TextTheme text) {
    if (_days.isEmpty) {
      return Panel(
        padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
        child: Center(
          child: Text(
            'Belum ada aktivitas bulan ini.',
            style: text.bodyMedium?.copyWith(color: colors.onSurfaceVariant),
          ),
        ),
      );
    }

    final recent = _days.take(4).toList();
    return Panel(
      child: Column(
        children: [
          for (var i = 0; i < recent.length; i++) ...[
            if (i > 0) Divider(height: 1, color: colors.outlineVariant),
            DayRow(recent[i]),
          ],
        ],
      ),
    );
  }
}