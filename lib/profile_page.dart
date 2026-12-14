import 'package:material_ui/material_ui.dart';

import 'api_service.dart';
import 'ui_parts.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key, required this.user, required this.onLogout});

  final Map<String, dynamic> user;
  final VoidCallback onLogout;

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  String _deviceId = '-';

  @override
  void initState() {
    super.initState();
    _loadDevice();
  }

  Future<void> _loadDevice() async {
    try {
      final id = await ApiService.deviceId();
      if (!mounted) return;
      setState(() {
        _deviceId = id.length > 10
            ? '${id.substring(0, 4)}...${id.substring(id.length - 4)}'
            : id;
      });
    } catch (_) {}
  }

  Future<void> _changePassword() async {
    final message = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const _PasswordSheet(),
    );
    if (message != null && mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(message),
            behavior: SnackBarBehavior.floating,
          ),
        );
    }
  }

  Future<void> _confirmLogout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Keluar dari aplikasi?'),
        content:
        const Text('Anda perlu masuk kembali untuk melakukan absensi.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await ApiService.logout();
    widget.onLogout();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final top = MediaQuery.of(context).padding.top;

    final name = widget.user['name']?.toString() ?? '-';
    final nip = widget.user['nip']?.toString() ?? '-';
    final unit = widget.user['unit_kerja']?.toString() ?? '-';
    final email = widget.user['email']?.toString() ?? '-';

    return Material(
      color: kPageBg,
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          Container(
            width: double.infinity,
            padding: EdgeInsets.fromLTRB(20, top + 18, 20, 24),
            decoration: BoxDecoration(
              color: colors.primary,
              borderRadius:
              const BorderRadius.vertical(bottom: Radius.circular(16)),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 32,
                  backgroundColor: Colors.white,
                  child: Text(
                    initialsOf(name),
                    style: TextStyle(
                      color: colors.primary,
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: text.titleLarge?.copyWith(
                          color: colors.onPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        unit,
                        style: text.bodyMedium
                            ?.copyWith(color: Colors.white70),
                      ),
                      Text(
                        'NIP $nip',
                        style:
                        text.bodySmall?.copyWith(color: Colors.white70),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SectionLabel('Informasi Pegawai'),
                const SizedBox(height: 10),
                Panel(
                  child: Column(
                    children: [
                      InfoRow('Nama', name),
                      Divider(height: 1, color: colors.outlineVariant),
                      InfoRow('NIP', nip),
                      Divider(height: 1, color: colors.outlineVariant),
                      InfoRow('Unit kerja', unit),
                      Divider(height: 1, color: colors.outlineVariant),
                      InfoRow('Email', email),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                const SectionLabel('Perangkat'),
                const SizedBox(height: 10),
                Panel(
                  child: Column(
                    children: [
                      InfoRow('ID perangkat', _deviceId),
                      Divider(height: 1, color: colors.outlineVariant),
                      const InfoRow('Status', 'Terikat ke akun ini'),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                const SectionLabel('Keamanan'),
                const SizedBox(height: 10),
                Panel(
                  child: InkWell(
                    onTap: _changePassword,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Ubah kata sandi',
                              style: text.bodyMedium
                                  ?.copyWith(fontWeight: FontWeight.w600),
                            ),
                          ),
                          Icon(
                            Icons.chevron_right,
                            color: colors.onSurfaceVariant,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 28),
                OutlinedButton(
                  onPressed: _confirmLogout,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: colors.error,
                    backgroundColor: Colors.white,
                    side: BorderSide(
                      color: colors.error.withValues(alpha: 0.5),
                    ),
                    minimumSize: const Size.fromHeight(52),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text('Keluar'),
                ),
                const SizedBox(height: 24),
                Center(
                  child: Text(
                    'Absensi Kejari Depok  |  Versi 1.0.0',
                    style: text.bodySmall
                        ?.copyWith(color: colors.onSurfaceVariant),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PasswordSheet extends StatefulWidget {
  const _PasswordSheet();

  @override
  State<_PasswordSheet> createState() => _PasswordSheetState();
}

class _PasswordSheetState extends State<_PasswordSheet> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();

  bool _obscure = true;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final cur = _current.text;
    final next = _next.text;
    final confirm = _confirm.text;

    if (cur.isEmpty || next.isEmpty || confirm.isEmpty) {
      setState(() => _error = 'Semua kolom wajib diisi.');
      return;
    }
    if (next.length < 8) {
      setState(() => _error = 'Kata sandi baru minimal 8 karakter.');
      return;
    }
    if (next != confirm) {
      setState(() => _error = 'Konfirmasi kata sandi tidak sama.');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final message = await ApiService.changePassword(cur, next, confirm);
      if (!mounted) return;
      Navigator.of(context).pop(message);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Tidak dapat terhubung ke server.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Ubah kata sandi',
              style: text.titleLarge?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _current,
              obscureText: _obscure,
              decoration: const InputDecoration(labelText: 'Kata sandi saat ini'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _next,
              obscureText: _obscure,
              decoration: InputDecoration(
                labelText: 'Kata sandi baru',
                helperText: 'Minimal 8 karakter',
                suffixIcon: IconButton(
                  tooltip: _obscure ? 'Tampilkan' : 'Sembunyikan',
                  icon: Icon(
                    _obscure
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                  onPressed: () => setState(() => _obscure = !_obscure),
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _confirm,
              obscureText: _obscure,
              decoration:
              const InputDecoration(labelText: 'Ulangi kata sandi baru'),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: TextStyle(color: colors.error)),
            ],
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _saving ? null : _save,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: _saving
                  ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2.5),
              )
                  : const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
  }
}