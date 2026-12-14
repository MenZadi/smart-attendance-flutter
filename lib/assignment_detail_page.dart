import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import 'api_service.dart';
import 'device_security.dart';
import 'evidence_stamp.dart';
import 'location_service.dart';
import 'ui_parts.dart';
import 'place_service.dart';

class AssignmentDetailPage extends StatefulWidget {
  const AssignmentDetailPage({
    super.key,
    required this.assignmentId,
    required this.officerName,
    required this.nip,
  });

  final int assignmentId;
  final String officerName;
  final String nip;

  @override
  State<AssignmentDetailPage> createState() => _AssignmentDetailPageState();
}

class _AssignmentDetailPageState extends State<AssignmentDetailPage> {
  bool _loading = true;
  String? _busyLabel;
  String? _error;
  Map<String, dynamic>? _a;
  List<Map<String, dynamic>> _photos = [];
  Map<String, String> _imgHeaders = {};

  bool get _busy => _busyLabel != null;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
      );
  }

  Future<void> _load() async {
    try {
      final data = await ApiService.assignment(widget.assignmentId);
      final headers = await ApiService.authHeaders();
      if (!mounted) return;
      setState(() {
        _a = Map<String, dynamic>.from(data['assignment'] as Map);
        _photos = (data['photos'] as List)
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
        _imgHeaders = headers;
        _error = null;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Tidak dapat terhubung ke server.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  // ------------------------------------------------------------ status

  Future<void> _setStatus(String status) async {
    if (status == 'selesai') {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Selesaikan penugasan?'),
          content: const Text(
            'Setelah diselesaikan, foto bukti baru tidak dapat ditambahkan.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Selesaikan'),
            ),
          ],
        ),
      );
      if (ok != true) return;
    }

    setState(() => _busyLabel = 'Memperbarui status...');
    try {
      final msg =
      await ApiService.setAssignmentStatus(widget.assignmentId, status);
      _toast(msg);
      await _load();
    } on ApiException catch (e) {
      _toast(e.message);
    } catch (_) {
      _toast('Tidak dapat terhubung ke server.');
    } finally {
      if (mounted) setState(() => _busyLabel = null);
    }
  }

  Future<void> _capture() async {
    final a = _a;
    if (a == null) return;

    setState(() => _busyLabel = 'Menyiapkan kamera...');
    try {
      // Cek GPS lebih dulu agar gagal cepat sebelum foto diambil.
      await LocationService.ensureReady();

      // Hanya kamera; tidak ada pilihan dari galeri.
      final shot = await ImagePicker().pickImage(
        source: ImageSource.camera,
        preferredCameraDevice: CameraDevice.rear,
        maxWidth: 1920,
        imageQuality: 90,
      );
      if (shot == null) return;

      if (mounted) setState(() => _busyLabel = 'Memproses foto...');
      final pos = await LocationService.current();
      if (pos.isMocked) {
        throw ApiException(
          'Lokasi palsu terdeteksi. Nonaktifkan aplikasi lokasi palsu.',
        );
      }

      // Cap waktu memakai jam server (WIB), bukan jam HP.
      final offset = await ApiService.serverTimeOffset();
      final place = await PlaceService.lookup(pos.latitude, pos.longitude);
      final wib =
      DateTime.now().toUtc().add(offset).add(const Duration(hours: 7));
      final stamp =
          '${kHari[wib.weekday - 1]}, ${wib.day} ${kBulan[wib.month - 1]} ${wib.year}'
          '  ${two(wib.hour)}:${two(wib.minute)}:${two(wib.second)} WIB';

      final lines = [
        '${widget.officerName} | NIP ${widget.nip}',
        'Penugasan: ${a['title']}',
        stamp,
        'Lokasi: ${place ?? 'Nama tempat tidak tersedia'}',
        'GPS ${pos.latitude.toStringAsFixed(6)}, ${pos.longitude.toStringAsFixed(6)}'
            ' (akurasi ${pos.accuracy.round()} m)',
      ];

      final bytes = await EvidenceStamp.apply(await shot.readAsBytes(), lines);

      if (!mounted) return;
      setState(() => _busyLabel = null);
      final caption = await showDialog<String>(
        context: context,
        barrierDismissible: false,
        builder: (_) => _PreviewDialog(bytes: bytes),
      );
      if (caption == null || !mounted) return;

      setState(() => _busyLabel = 'Mengunggah foto...');
      final flags = await DeviceFlags.collect();
      final msg = await ApiService.uploadEvidence(
        assignmentId: widget.assignmentId,
        bytes: bytes,
        pos: pos,
        flags: flags,
        clientTime: wib.toIso8601String(),
        placeName: place,
        caption: caption,
      );
      _toast(msg);
      await _load();
    } on ApiException catch (e) {
      _toast(e.message);
    } catch (e) {
      _toast('Gagal: $e');
    } finally {
      if (mounted) setState(() => _busyLabel = null);
    }
  }

  void _viewPhoto(Map<String, dynamic> p) {
    final id = (p['id'] as num).toInt();
    final caption = p['caption']?.toString() ?? '';
    final place = p['place_name']?.toString() ?? '';

    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: SafeArea(
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: IconButton(
                  tooltip: 'Tutup',
                  icon: const Icon(Icons.close, color: Colors.white),
                  onPressed: () => Navigator.of(ctx).pop(),
                ),
              ),
              Expanded(
                child: InteractiveViewer(
                  child: Center(
                    child: Image.network(
                      ApiService.photoUrl(id),
                      headers: _imgHeaders,
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => const Icon(
                        Icons.broken_image_outlined,
                        color: Colors.white54,
                        size: 48,
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${dateLabel(p['date'].toString())}  ${p['time']} WIB',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (place.isNotEmpty)
                      Text(
                        place,
                        style: const TextStyle(color: Colors.white70),
                      ),
                    Text(
                      'GPS ${p['latitude']}, ${p['longitude']}',
                      style: const TextStyle(color: Colors.white70),
                    ),
                    if (caption.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        caption,
                        style: const TextStyle(color: Colors.white),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // --------------------------------------------------------------------- UI

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: kPageBg,
      appBar: AppBar(
        title: const Text('Detail Penugasan'),
        backgroundColor: colors.primary,
        foregroundColor: colors.onPrimary,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () {
                  setState(() => _loading = true);
                  _load();
                },
                child: const Text('Coba lagi'),
              ),
            ],
          ),
        ),
      )
          : _content(colors),
    );
  }

  Widget _content(ColorScheme colors) {
    final text = Theme.of(context).textTheme;
    final a = _a!;
    final status = a['status']?.toString() ?? '';
    final divider = Divider(height: 1, color: colors.outlineVariant);

    String valueOf(String key) {
      final v = a[key]?.toString() ?? '';
      return v.isEmpty ? '-' : v;
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        children: [
          Panel(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          valueOf('title'),
                          style: text.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                      const SizedBox(width: 12),
                      AssignmentStatusText(status),
                    ],
                  ),
                ),
                divider,
                InfoRow('Tanggal', dateLabel(a['scheduled_date'].toString())),
                divider,
                InfoRow('Lokasi', valueOf('location_name')),
                divider,
                InfoRow('Mulai', valueOf('started_at')),
                divider,
                InfoRow('Selesai', valueOf('finished_at')),
                divider,
                InfoRow('Uraian', valueOf('description')),
              ],
            ),
          ),
          if (_busy) ...[
            const SizedBox(height: 12),
            Panel(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  ),
                  const SizedBox(width: 12),
                  Text(_busyLabel!),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          ..._actions(status, colors, text),
          const SizedBox(height: 24),
          SectionLabel('Bukti Foto (${_photos.length})'),
          const SizedBox(height: 10),
          _photoGrid(colors, text),
        ],
      ),
    );
  }

  List<Widget> _actions(String status, ColorScheme colors, TextTheme text) {
    final shape =
    RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));

    if (status == 'direncanakan') {
      return [
        FilledButton.icon(
          onPressed: _busy ? null : () => _setStatus('berjalan'),
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
            shape: shape,
          ),
          icon: const Icon(Icons.play_arrow),
          label: const Text('Mulai Penugasan'),
        ),
      ];
    }

    if (status == 'berjalan') {
      return [
        FilledButton.icon(
          onPressed: _busy ? null : _capture,
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
            shape: shape,
          ),
          icon: const Icon(Icons.photo_camera),
          label: const Text('Ambil Foto Bukti'),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: (_busy || _photos.isEmpty)
              ? null
              : () => _setStatus('selesai'),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
            backgroundColor: Colors.white,
            shape: shape,
          ),
          icon: const Icon(Icons.check),
          label: const Text('Selesaikan Penugasan'),
        ),
        if (_photos.isEmpty) ...[
          const SizedBox(height: 8),
          Text(
            'Minimal satu foto bukti diperlukan sebelum penugasan diselesaikan.',
            textAlign: TextAlign.center,
            style: text.bodySmall?.copyWith(color: colors.onSurfaceVariant),
          ),
        ],
      ];
    }

    return const [];
  }

  Widget _photoGrid(ColorScheme colors, TextTheme text) {
    if (_photos.isEmpty) {
      return Panel(
        padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
        child: Column(
          children: [
            Icon(
              Icons.photo_library_outlined,
              size: 34,
              color: colors.onSurfaceVariant,
            ),
            const SizedBox(height: 8),
            Text(
              'Belum ada foto bukti',
              style: text.bodyMedium?.copyWith(color: colors.onSurfaceVariant),
            ),
          ],
        ),
      );
    }

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: _photos.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
      ),
      itemBuilder: (_, i) {
        final p = _photos[i];
        final id = (p['id'] as num).toInt();
        return GestureDetector(
          onTap: () => _viewPhoto(p),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.network(
                  ApiService.photoUrl(id),
                  headers: _imgHeaders,
                  fit: BoxFit.cover,
                  cacheWidth: 360,
                  errorBuilder: (_, __, ___) => Container(
                    color: colors.surfaceContainerHighest,
                    child: Icon(
                      Icons.broken_image_outlined,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Container(
                    color: Colors.black54,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 3,
                    ),
                    child: Text(
                      '${p['time']}',
                      style: const TextStyle(color: Colors.white, fontSize: 11),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Pratinjau foto yang sudah dibubuhi cap, sebelum dikirim.
class _PreviewDialog extends StatefulWidget {
  const _PreviewDialog({required this.bytes});

  final Uint8List bytes;

  @override
  State<_PreviewDialog> createState() => _PreviewDialogState();
}

class _PreviewDialogState extends State<_PreviewDialog> {
  final _caption = TextEditingController();

  @override
  void dispose() {
    _caption.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Periksa foto bukti',
              style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.memory(widget.bytes),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _caption,
              maxLength: 200,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Keterangan (opsional)',
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Batal'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: () =>
                        Navigator.of(context).pop(_caption.text.trim()),
                    child: const Text('Kirim'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}