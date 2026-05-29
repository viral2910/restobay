import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../utils/theme.dart';
import '../../widgets/shared_widgets.dart';
import '../../services/api_service.dart';

class BillingScreen extends StatefulWidget {
  const BillingScreen({super.key});
  @override
  State<BillingScreen> createState() => _BillingScreenState();
}

class _BillingScreenState extends State<BillingScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabs;
  bool _loading = true;
  String? _error;
  Map<String, dynamic>? _wallet;
  Map<String, dynamic>? _plan;
  List<dynamic> _plans = [];
  List<dynamic> _txns = [];
  Map<String, dynamic>? _pending;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
    _load();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await ApiService.instance.get('/billing');
      final data = res['data'] as Map<String, dynamic>;
      setState(() {
        _wallet = data['wallet'] as Map<String, dynamic>?;
        _plan = data['plan'] as Map<String, dynamic>?;
        _plans = data['plans'] as List<dynamic>? ?? [];
        _txns = data['txns'] as List<dynamic>? ?? [];
        _pending = data['pending'] as Map<String, dynamic>?;
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  double get _balance =>
      double.tryParse(_wallet?['balance']?.toString() ?? '0') ?? 0;
  bool get _isLow => _balance < 50;

  void _showTopupSheet() {
    if (_pending != null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('You already have a pending top-up request.'),
          backgroundColor: AppTheme.red));
      return;
    }
    final amtCtrl = TextEditingController();
    final refCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    String method = 'upi';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(builder: (ctx, ss) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        final t3 = isDark ? AppTheme.text3Dark : AppTheme.text3;
        return Padding(
          padding:
              EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Request Wallet Top-up',
                      style:
                          TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  Text('Your request will be reviewed and approved by admin.',
                      style: TextStyle(color: t3, fontSize: 12)),
                  const SizedBox(height: 16),
                  Row(
                      children: ['100', '500', '1000', '2000']
                          .map((a) => Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: GestureDetector(
                                  onTap: () => amtCtrl.text = a,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 14, vertical: 8),
                                    decoration: BoxDecoration(
                                      color: AppTheme.primary.withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                          color: AppTheme.primary
                                              .withOpacity(0.3)),
                                    ),
                                    child: Text('₹$a',
                                        style: const TextStyle(
                                            color: AppTheme.primary,
                                            fontWeight: FontWeight.w700)),
                                  ),
                                ),
                              ))
                          .toList()),
                  const SizedBox(height: 12),
                  TextField(
                      controller: amtCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                          labelText: 'Amount (₹)', prefixText: '₹ ')),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: method,
                    decoration:
                        const InputDecoration(labelText: 'Payment Method'),
                    items: ['upi', 'neft', 'card', 'cash', 'cheque']
                        .map((m) => DropdownMenuItem(
                            value: m, child: Text(m.toUpperCase())))
                        .toList(),
                    onChanged: (v) => ss(() => method = v!),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                      controller: refCtrl,
                      decoration: const InputDecoration(
                          labelText: 'Payment Reference (optional)',
                          hintText: 'UTR / Transaction ID')),
                  const SizedBox(height: 12),
                  TextField(
                      controller: noteCtrl,
                      decoration:
                          const InputDecoration(labelText: 'Note (optional)')),
                  const SizedBox(height: 16),
                  SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () async {
                          final amt = double.tryParse(amtCtrl.text) ?? 0;
                          if (amt <= 0) return;
                          Navigator.pop(ctx);
                          try {
                            await ApiService.instance.post('/billing/topup', {
                              'amount': amt,
                              'payment_method': method,
                              'payment_reference':
                                  refCtrl.text.isEmpty ? null : refCtrl.text,
                              'note':
                                  noteCtrl.text.isEmpty ? null : noteCtrl.text,
                            });
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                      content:
                                          Text('Top-up request submitted.'),
                                      backgroundColor: AppTheme.accent));
                              _load();
                            }
                          } catch (e) {
                            if (mounted)
                              ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                      content: Text(e.toString()),
                                      backgroundColor: AppTheme.red));
                          }
                        },
                        child: const Text('Submit Request'),
                      )),
                ]),
          ),
        );
      }),
    );
  }

  void _subscribe(Map<String, dynamic> plan) {
    if (plan['id'].toString() == _plan?['id']?.toString()) return;
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Switch to ${plan['name']}?',
            style: const TextStyle(fontWeight: FontWeight.w800)),
        content: Text(
            '${plan['description']}\n\nPrice: ${plan['slug'] == 'order' ? '₹1 per order' : plan['slug'] == 'yearly' ? '₹${plan['price_yearly']}/year' : 'Free'}'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              try {
                await ApiService.instance.post('/billing/subscribe',
                    {'plan_id': plan['id'], 'cycle': 'yearly'});
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                      content: Text('Switched to ${plan['name']}'),
                      backgroundColor: AppTheme.accent));
                  _load();
                }
              } catch (e) {
                if (mounted)
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                      content: Text(e.toString()),
                      backgroundColor: AppTheme.red));
              }
            },
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final fmt = NumberFormat('#,##0.00', 'en_IN');
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final t2 = isDark ? AppTheme.text2Dark : AppTheme.text2;
    final t3 = isDark ? AppTheme.text3Dark : AppTheme.text3;
    final surface = isDark ? AppTheme.surfaceDark : AppTheme.surface;
    final divider = isDark ? AppTheme.borderDark : AppTheme.border;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Billing & Plans'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _load)
        ],
        bottom: TabBar(
          controller: _tabs,
          tabs: const [Tab(text: 'Plans & Wallet'), Tab(text: 'Transactions')],
          labelColor: AppTheme.primary,
          indicatorColor: AppTheme.primary,
        ),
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
              : TabBarView(controller: _tabs, children: [
                  // Plans & Wallet
                  RefreshIndicator(
                    onRefresh: _load,
                    child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(16),
                      child: Column(children: [
                        // Wallet hero
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                                colors: [Color(0xFFF97316), Color(0xFFEA580C)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight),
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: [
                              BoxShadow(
                                  color:
                                      const Color(0xFFF97316).withOpacity(0.3),
                                  blurRadius: 20,
                                  offset: const Offset(0, 8))
                            ],
                          ),
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('Wallet Balance',
                                    style: TextStyle(
                                        color: Colors.white70,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600)),
                                const SizedBox(height: 6),
                                Text('₹${fmt.format(_balance)}',
                                    style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 40,
                                        fontWeight: FontWeight.w900)),
                                const SizedBox(height: 8),
                                Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 12, vertical: 5),
                                        decoration: BoxDecoration(
                                            color:
                                                Colors.white.withOpacity(0.2),
                                            borderRadius:
                                                BorderRadius.circular(20)),
                                        child: Text(
                                            '${_plan?['icon'] ?? '📦'} ${_plan?['name'] ?? 'No Plan'}',
                                            style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 12,
                                                fontWeight: FontWeight.w700)),
                                      ),
                                      ElevatedButton.icon(
                                        onPressed: _showTopupSheet,
                                        style: ElevatedButton.styleFrom(
                                            backgroundColor: Colors.white,
                                            foregroundColor:
                                                const Color(0xFFF97316),
                                            elevation: 0),
                                        icon: const Icon(Icons.add, size: 16),
                                        label: const Text('Top Up',
                                            style: TextStyle(
                                                fontWeight: FontWeight.w700)),
                                      ),
                                    ]),
                                if (_pending != null) ...[
                                  const SizedBox(height: 12),
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                        color: Colors.white.withOpacity(0.15),
                                        borderRadius: BorderRadius.circular(8)),
                                    child: Row(children: [
                                      const Icon(Icons.hourglass_top,
                                          color: Colors.white, size: 16),
                                      const SizedBox(width: 6),
                                      Text(
                                          'Pending top-up of ₹${fmt.format(double.tryParse(_pending!['amount']?.toString() ?? '0') ?? 0)} awaiting approval.',
                                          style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 12)),
                                    ]),
                                  ),
                                ],
                                if (_isLow) ...[
                                  const SizedBox(height: 12),
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                        color: Colors.white.withOpacity(0.15),
                                        borderRadius: BorderRadius.circular(8)),
                                    child: const Row(children: [
                                      Icon(Icons.warning_amber,
                                          color: Colors.white, size: 16),
                                      SizedBox(width: 6),
                                      Text(
                                          'Low balance! Top up to continue receiving orders.',
                                          style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 12)),
                                    ]),
                                  ),
                                ],
                              ]),
                        ),
                        const SizedBox(height: 24),
                        const Align(
                            alignment: Alignment.centerLeft,
                            child: Text('Choose a Plan',
                                style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800))),
                        const SizedBox(height: 12),
                        ..._plans.map((p) {
                          final plan = p as Map<String, dynamic>;
                          final isActive =
                              plan['id'].toString() == _plan?['id']?.toString();
                          final color =
                              _hexColor(plan['color'] as String? ?? '#6b7280');
                          final features = _parseFeatures(plan['features']);
                          final priceLabel = plan['slug'] == 'order'
                              ? '₹1 per order, wallet-based'
                              : plan['slug'] == 'yearly'
                                  ? '₹${plan['price_yearly']}/year'
                                  : plan['slug'] == 'basic'
                                      ? '₹${plan['price_monthly']}/month'
                                      : 'Free';
                          return Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: surface,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                  color: isActive ? color : divider,
                                  width: isActive ? 2 : 1),
                            ),
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Row(children: [
                                          Text(plan['icon'] as String? ?? '📦',
                                              style: const TextStyle(
                                                  fontSize: 24)),
                                          const SizedBox(width: 10),
                                          Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                    plan['name'] as String? ??
                                                        '',
                                                    style: const TextStyle(
                                                        fontWeight:
                                                            FontWeight.w800,
                                                        fontSize: 16)),
                                                Text(priceLabel,
                                                    style: TextStyle(
                                                        color: t3,
                                                        fontSize: 12)),
                                              ]),
                                        ]),
                                        isActive
                                            ? Container(
                                                padding: const EdgeInsets.symmetric(
                                                    horizontal: 10,
                                                    vertical: 4),
                                                decoration: BoxDecoration(
                                                    color:
                                                        color.withOpacity(0.1),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            20),
                                                    border: Border.all(
                                                        color: color
                                                            .withOpacity(0.3))),
                                                child: Text('CURRENT',
                                                    style: TextStyle(
                                                        color: color,
                                                        fontSize: 10,
                                                        fontWeight:
                                                            FontWeight.w800)))
                                            : ElevatedButton(
                                                onPressed: () =>
                                                    _subscribe(plan),
                                                style: ElevatedButton.styleFrom(
                                                    backgroundColor: color,
                                                    padding:
                                                        const EdgeInsets.symmetric(horizontal: 14, vertical: 8)),
                                                child: const Text('Switch', style: TextStyle(fontSize: 12))),
                                      ]),
                                  if (features.isNotEmpty) ...[
                                    const SizedBox(height: 14),
                                    ...features.map((f) => Padding(
                                          padding:
                                              const EdgeInsets.only(bottom: 5),
                                          child: Row(children: [
                                            Icon(Icons.check_circle,
                                                color: color, size: 14),
                                            const SizedBox(width: 8),
                                            Text(f,
                                                style: TextStyle(
                                                    color: t2, fontSize: 13)),
                                          ]),
                                        )),
                                  ],
                                ]),
                          );
                        }),
                      ]),
                    ),
                  ),

                  // Transactions
                  _txns.isEmpty
                      ? const EmptyState(
                          message: 'No transactions yet',
                          icon: Icons.receipt_long_outlined)
                      : RefreshIndicator(
                          onRefresh: _load,
                          child: ListView.separated(
                            padding: const EdgeInsets.all(12),
                            itemCount: _txns.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 8),
                            itemBuilder: (_, i) {
                              final txn = _txns[i] as Map<String, dynamic>;
                              final isCredit = txn['type'] == 'credit';
                              final amt = double.tryParse(
                                      txn['amount']?.toString() ?? '0') ??
                                  0;
                              return Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                    color: surface,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: divider)),
                                child: Row(children: [
                                  Container(
                                    width: 40,
                                    height: 40,
                                    decoration: BoxDecoration(
                                        color: (isCredit
                                                ? AppTheme.accent
                                                : AppTheme.red)
                                            .withOpacity(0.1),
                                        shape: BoxShape.circle),
                                    child: Icon(
                                        isCredit
                                            ? Icons.arrow_downward
                                            : Icons.arrow_upward,
                                        color: isCredit
                                            ? AppTheme.accent
                                            : AppTheme.red,
                                        size: 18),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                      child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                        Text(
                                            txn['description'] as String? ?? '',
                                            style: const TextStyle(
                                                fontWeight: FontWeight.w600)),
                                        Text(
                                            '${txn['reference'] ?? ''} · ${_formatDate(txn['created_at'] as String?)}',
                                            style: TextStyle(
                                                color: t3, fontSize: 11)),
                                      ])),
                                  Text(
                                      '${isCredit ? '+' : '-'}₹${fmt.format(amt)}',
                                      style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          color: isCredit
                                              ? AppTheme.accent
                                              : AppTheme.red,
                                          fontSize: 15)),
                                ]),
                              );
                            },
                          ),
                        ),
                ]),
    );
  }

  Color _hexColor(String hex) {
    try {
      return Color(int.parse('FF${hex.replaceAll('#', '')}', radix: 16));
    } catch (_) {
      return AppTheme.text3;
    }
  }

  List<String> _parseFeatures(dynamic raw) {
    if (raw == null) return [];
    if (raw is List) return raw.map((e) => e.toString()).toList();
    if (raw is String) {
      try {
        return raw
            .replaceAll('[', '')
            .replaceAll(']', '')
            .replaceAll('"', '')
            .split(',')
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList();
      } catch (_) {}
    }
    return [];
  }

  String _formatDate(String? dt) {
    if (dt == null) return '';
    try {
      return DateFormat('dd MMM yyyy').format(DateTime.parse(dt));
    } catch (_) {
      return dt.substring(0, 10);
    }
  }
}
