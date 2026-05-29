import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../services/api_service.dart';
import '../../utils/theme.dart';
import '../../widgets/shared_widgets.dart';

class QrScreen extends StatefulWidget {
  const QrScreen({super.key});
  @override
  State<QrScreen> createState() => _QrScreenState();
}

class _QrScreenState extends State<QrScreen> {
  bool _loading = true;
  String? _error;
  List<dynamic> _tables = [];
  List<dynamic> _sections = [];
  int? _restaurantId;
  String? _restaurantName;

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
      final results = await Future.wait([
        ApiService.instance.get('/tables'),
        ApiService.instance.get('/sections'),
        ApiService.instance.get('/auth/me'),
      ]);
      final tables = results[0]['data'] as List<dynamic>? ?? [];
      final sections = results[1]['data'] as List<dynamic>? ?? [];
      final me = results[2]['data'] as Map<String, dynamic>?;
      final restaurant = me?['restaurant'] as Map<String, dynamic>?;
      setState(() {
        _tables = tables;
        _sections = sections;
        _restaurantId = (restaurant?['id'] as num?)?.toInt();
        _restaurantName = restaurant?['name'] as String?;
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  String _restaurantUrl() =>
      'https://restobay.com/order.html?rid=$_restaurantId';
  String _tableUrl(int tableId) =>
      'https://restobay.com/order.html?rid=$_restaurantId&table_id=$tableId';

  Map<String, List<dynamic>> get _grouped {
    final sectionMap = {
      for (final s in _sections)
        (s['id'] as num).toInt(): s['name'] as String? ?? 'Unknown'
    };
    final m = <String, List<dynamic>>{};
    for (final t in _tables) {
      final sid =
          t['section_id'] != null ? (t['section_id'] as num).toInt() : null;
      final sName =
          sid != null ? (sectionMap[sid] ?? 'No Section') : 'No Section';
      m.putIfAbsent(sName, () => []).add(t);
    }
    return m;
  }

  void _showQrDetail(String label, String url, String sublabel) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) =>
          _QrDetailSheet(label: label, url: url, sublabel: sublabel),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final t3 = isDark ? AppTheme.text3Dark : AppTheme.text3;

    return Scaffold(
      appBar: AppBar(
        title: const Text('QR Codes'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _load)
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(_error!, style: const TextStyle(color: AppTheme.red)),
                  const SizedBox(height: 12),
                  ElevatedButton(onPressed: _load, child: const Text('Retry')),
                ]))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(16),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Info banner
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: AppTheme.blue.withOpacity(0.07),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                  color: AppTheme.blue.withOpacity(0.2)),
                            ),
                            child: const Row(children: [
                              Icon(Icons.info_outline,
                                  color: AppTheme.blue, size: 20),
                              SizedBox(width: 10),
                              Expanded(
                                  child: Text(
                                'Customer scans QR → opens order menu with table pre-selected.',
                                style: TextStyle(
                                    color: AppTheme.blue, fontSize: 12),
                              )),
                            ]),
                          ),
                          const SizedBox(height: 20),

                          // Restaurant QR
                          if (_restaurantId != null) ...[
                            const Text('Restaurant QR',
                                style: TextStyle(
                                    fontSize: 15, fontWeight: FontWeight.w700)),
                            const SizedBox(height: 10),
                            _QrCard(
                              label: _restaurantName ?? 'Restaurant',
                              sublabel: 'General order link',
                              onTap: () => _showQrDetail(
                                  _restaurantName ?? 'Restaurant',
                                  _restaurantUrl(),
                                  'General order link'),
                            ),
                            const SizedBox(height: 20),
                          ],

                          // Table QRs
                          if (_tables.isEmpty)
                            const EmptyState(
                                message: 'No tables found.',
                                icon: Icons.qr_code_outlined)
                          else
                            ..._grouped.entries.map((entry) => Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(children: [
                                      Icon(Icons.layers, size: 14, color: t3),
                                      const SizedBox(width: 6),
                                      Text(entry.key,
                                          style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w700,
                                              color: t3,
                                              letterSpacing: 0.5)),
                                      const SizedBox(width: 8),
                                      const Expanded(child: Divider()),
                                    ]),
                                    const SizedBox(height: 10),
                                    GridView.count(
                                      crossAxisCount: 3,
                                      shrinkWrap: true,
                                      physics:
                                          const NeverScrollableScrollPhysics(),
                                      crossAxisSpacing: 10,
                                      mainAxisSpacing: 10,
                                      childAspectRatio: 1.1,
                                      children: entry.value.map((t) {
                                        final table = t as Map<String, dynamic>;
                                        final tid =
                                            (table['id'] as num).toInt();
                                        final name = table['name'] as String? ??
                                            table['table_number'] as String? ??
                                            'Table';
                                        final cap =
                                            table['capacity']?.toString() ?? '';
                                        return _QrCard(
                                          label: name,
                                          sublabel: cap.isNotEmpty
                                              ? '$cap seats'
                                              : '',
                                          compact: true,
                                          onTap: _restaurantId != null
                                              ? () => _showQrDetail(
                                                  name,
                                                  _tableUrl(tid),
                                                  '$cap seats · ${entry.key}')
                                              : null,
                                        );
                                      }).toList(),
                                    ),
                                    const SizedBox(height: 16),
                                  ],
                                )),
                        ]),
                  ),
                ),
    );
  }
}

class _QrCard extends StatelessWidget {
  final String label, sublabel;
  final VoidCallback? onTap;
  final bool compact;
  const _QrCard(
      {required this.label,
      required this.sublabel,
      required this.onTap,
      this.compact = false});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppTheme.surfaceDark : AppTheme.surface;
    final border = isDark ? AppTheme.borderDark : AppTheme.border;
    final t1 = isDark ? AppTheme.text1Dark : AppTheme.text1;
    final t3 = isDark ? AppTheme.text3Dark : AppTheme.text3;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.all(compact ? 10 : 14),
        decoration: BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: border),
        ),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
                color: AppTheme.primary.withOpacity(0.08),
                borderRadius: BorderRadius.circular(8)),
            child: Icon(Icons.qr_code_2,
                color: AppTheme.primary, size: compact ? 24 : 32),
          ),
          const SizedBox(height: 6),
          Text(label,
              style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: compact ? 11 : 13,
                  color: t1),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis),
          if (sublabel.isNotEmpty)
            Text(sublabel,
                style: TextStyle(color: t3, fontSize: 10),
                textAlign: TextAlign.center),
        ]),
      ),
    );
  }
}

class _QrDetailSheet extends StatelessWidget {
  final String label, url, sublabel;
  const _QrDetailSheet(
      {required this.label, required this.url, required this.sublabel});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final border = isDark ? AppTheme.borderDark : AppTheme.border;
    final t3 = isDark ? AppTheme.text3Dark : AppTheme.text3;
    final bg = isDark ? AppTheme.backgroundDark : AppTheme.background;

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Center(
            child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                    color: border, borderRadius: BorderRadius.circular(2)))),
        const SizedBox(height: 20),
        Text(label,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
        Text(sublabel, style: TextStyle(color: t3, fontSize: 13)),
        const SizedBox(height: 24),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: border),
            boxShadow: [
              BoxShadow(
                  color: Colors.black.withOpacity(0.06),
                  blurRadius: 12,
                  offset: const Offset(0, 4))
            ],
          ),
          child: QrImageView(data: url, version: QrVersions.auto, size: 180),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: border)),
          child: Text(url,
              style:
                  TextStyle(color: t3, fontSize: 10, fontFamily: 'monospace'),
              textAlign: TextAlign.center),
        ),
        const SizedBox(height: 20),
        Row(children: [
          Expanded(
              child: OutlinedButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: url));
              Navigator.pop(context);
              ScaffoldMessenger.of(context)
                  .showSnackBar(const SnackBar(content: Text('Link copied')));
            },
            icon: const Icon(Icons.copy, size: 16),
            label: const Text('Copy Link'),
          )),
          const SizedBox(width: 10),
          Expanded(
              child: ElevatedButton.icon(
            onPressed: () {
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Use a QR print app to print')));
            },
            icon: const Icon(Icons.print, size: 16),
            label: const Text('Print'),
          )),
        ]),
      ]),
    );
  }
}
