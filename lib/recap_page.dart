import 'package:material_ui/material_ui.dart';

import 'api_service.dart';
import 'ui_parts.dart';

class RecapPage extends StatefulWidget {
  const RecapPage({super.key, required this.refreshKey});

  final int refreshKey;

  @override
  State<RecapPage> createState() => _RecapPageState();
}

class _RecapPageState extends State<RecapPage> {
  late DateTime _month;
  bool _loading = true;
  String? _error;
  Map<String, dynamic> _summary = {};
  List<Map<String, dynamic>> _days = [];

  bool get _isCurrentMonth {
    final now = DateTime.now();
    return _month.year == now.year && _month.month == now.month;
  }

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _month = DateTime(now.year, now.month);
    _load();
  }

  @override
  void didUpdateWidget(covariant RecapPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshKey != widget.refreshKey) _load();
  }

  void _shift(int delta) {
    final next = DateTime(_month.year, _month.month + delta);
    final now = DateTime.now();
    if (next.isAfter(DateTime(now.year, now.month))) return;
    setState(() => _month = next);
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await ApiService.history(
        '${_month.year}-${two(_month.month)}',
      );
      if (!mounted) return;
      setState(() {
        _summary = Map<String, dynamic>.from(data['summary'] as Map);
        _days = (data['days'] as List)
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Tidak dapat terhubung ke server.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return Material(
      color: kPageBg,
      child: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          children: [
            const PageHeader(
              title: 'Rekap Absensi',
              subtitle: 'Riwayat kehadiran bulanan',
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      IconButton(
                        tooltip: 'Bulan sebelumnya',
                        onPressed: () => _shift(-1),
                        icon: const Icon(Icons.chevron_left),
                      ),
                      Expanded(
                        child: Center(
                          child: Text(
                            '${kBulan[_month.month - 1]} ${_month.year}',
                            style: text.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Bulan berikutnya',
                        onPressed: _isCurrentMonth ? null : () => _shift(1),
                        icon: const Icon(Icons.chevron_right),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _stats(colors, text),
                  const SizedBox(height: 24),
                  const SectionLabel('Riwayat Harian'),
                  const SizedBox(height: 10),
                  _list(colors, text),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stats(ColorScheme colors, TextTheme text) {
    int val(String key) => (_summary[key] as num?)?.toInt() ?? 0;

    Widget cell(String label, String value, {Color? color}) {
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Column(
            children: [
              Text(
                value,
                style: text.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                style: text.labelSmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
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
            cell('Hadir', '${val('hadir')}'),
            VerticalDivider(width: 1, color: colors.outlineVariant),
            cell('Tepat waktu', '${val('tepat_waktu')}'),
            VerticalDivider(width: 1, color: colors.outlineVariant),
            cell(
              'Terlambat',
              '${val('terlambat')}',
              color: val('terlambat') > 0 ? kLateColor : null,
            ),
            VerticalDivider(width: 1, color: colors.outlineVariant),
            cell('Jam kerja', durationLabel(val('menit_kerja'))),
          ],
        ),
      ),
    );
  }

  Widget _list(ColorScheme colors, TextTheme text) {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 40),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_error != null) {
      return Panel(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Text(_error!, textAlign: TextAlign.center),
            const SizedBox(height: 8),
            TextButton(onPressed: _load, child: const Text('Coba lagi')),
          ],
        ),
      );
    }
    if (_days.isEmpty) {
      return Panel(
        padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 16),
        child: Center(
          child: Text(
            'Belum ada data absensi pada bulan ini.',
            style: text.bodyMedium?.copyWith(color: colors.onSurfaceVariant),
          ),
        ),
      );
    }

    return Panel(
      child: Column(
        children: [
          for (var i = 0; i < _days.length; i++) ...[
            if (i > 0) Divider(height: 1, color: colors.outlineVariant),
            DayRow(_days[i]),
          ],
        ],
      ),
    );
  }
}