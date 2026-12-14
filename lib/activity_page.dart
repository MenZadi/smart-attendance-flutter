import 'package:material_ui/material_ui.dart';

import 'api_service.dart';
import 'assignment_detail_page.dart';
import 'assignment_form_page.dart';
import 'ui_parts.dart';

class ActivityPage extends StatefulWidget {
  const ActivityPage({super.key, required this.user});

  final Map<String, dynamic> user;

  @override
  State<ActivityPage> createState() => _ActivityPageState();
}

class _ActivityPageState extends State<ActivityPage> {
  static const _filters = [
    ('semua', 'Semua'),
    ('berjalan', 'Berjalan'),
    ('direncanakan', 'Direncanakan'),
    ('selesai', 'Selesai'),
  ];

  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _items = [];
  String _filter = 'semua';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await ApiService.assignments();
      if (!mounted) return;
      setState(() => _items = items);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Tidak dapat terhubung ke server.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _create() async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const AssignmentFormPage()),
    );
    if (created == true) _load();
  }

  Future<void> _open(Map<String, dynamic> item) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AssignmentDetailPage(
          assignmentId: (item['id'] as num).toInt(),
          officerName: widget.user['name']?.toString() ?? '-',
          nip: widget.user['nip']?.toString() ?? '-',
        ),
      ),
    );
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    final shown = _filter == 'semua'
        ? _items
        : _items.where((e) => e['status'] == _filter).toList();

    return Material(
      color: kPageBg,
      child: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          children: [
            PageHeader(
              title: 'Kegiatan',
              subtitle: 'Penugasan dan bukti kegiatan lapangan',
              trailing: FilledButton.tonalIcon(
                onPressed: _create,
                icon: const Icon(Icons.add),
                label: const Text('Baru'),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final f in _filters) ...[
                          ChoiceChip(
                            label: Text(f.$2),
                            selected: _filter == f.$1,
                            onSelected: (_) => setState(() => _filter = f.$1),
                          ),
                          const SizedBox(width: 8),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (_loading)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 40),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (_error != null)
                    Panel(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        children: [
                          Text(_error!, textAlign: TextAlign.center),
                          const SizedBox(height: 8),
                          TextButton(
                            onPressed: _load,
                            child: const Text('Coba lagi'),
                          ),
                        ],
                      ),
                    )
                  else if (shown.isEmpty)
                      Panel(
                        padding: const EdgeInsets.symmetric(
                          vertical: 36,
                          horizontal: 20,
                        ),
                        child: Column(
                          children: [
                            Icon(
                              Icons.assignment_outlined,
                              size: 36,
                              color: colors.onSurfaceVariant,
                            ),
                            const SizedBox(height: 10),
                            Text(
                              _items.isEmpty
                                  ? 'Belum ada penugasan'
                                  : 'Tidak ada penugasan pada filter ini',
                              style: text.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (_items.isEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                'Tekan Baru untuk membuat penugasan.',
                                style: text.bodySmall?.copyWith(
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ],
                        ),
                      )
                    else
                      for (final item in shown) ...[
                        _card(item, colors, text),
                        const SizedBox(height: 10),
                      ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _card(
      Map<String, dynamic> item,
      ColorScheme colors,
      TextTheme text,
      ) {
    final location = item['location_name']?.toString() ?? '';
    final photos = (item['photos_count'] as num?)?.toInt() ?? 0;

    return Panel(
      child: InkWell(
        onTap: () => _open(item),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      item['title']?.toString() ?? '-',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: text.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                  const SizedBox(width: 12),
                  AssignmentStatusText(item['status']?.toString() ?? ''),
                ],
              ),
              if (location.isNotEmpty) ...[
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(
                      Icons.place_outlined,
                      size: 16,
                      color: colors.onSurfaceVariant,
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        location,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodySmall
                            ?.copyWith(color: colors.onSurfaceVariant),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 10),
              Divider(height: 1, color: colors.outlineVariant),
              const SizedBox(height: 10),
              Row(
                children: [
                  Text(
                    dateLabel(item['scheduled_date'].toString()),
                    style: text.bodySmall
                        ?.copyWith(color: colors.onSurfaceVariant),
                  ),
                  const Spacer(),
                  Icon(
                    Icons.photo_camera_outlined,
                    size: 16,
                    color: colors.onSurfaceVariant,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '$photos foto',
                    style: text.bodySmall
                        ?.copyWith(color: colors.onSurfaceVariant),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}