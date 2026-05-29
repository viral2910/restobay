import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../utils/theme.dart';
import '../../widgets/shared_widgets.dart';
import '../../utils/safe_convert.dart';

class SuperAdminScreen extends StatefulWidget {
  const SuperAdminScreen({super.key});

  @override
  State<SuperAdminScreen> createState() => _SuperAdminScreenState();
}

class _SuperAdminScreenState extends State<SuperAdminScreen> with SingleTickerProviderStateMixin {
  late TabController _tabs;

  // Simulated data
  List<Map<String, dynamic>> _restaurants = [
    {'id': 1, 'name': 'Spice Garden', 'owner': 'Ravi Kumar', 'city': 'Mumbai', 'plan': 'annual', 'is_active': 1, 'balance': 342.50, 'orders': 1248, 'joined': '2025-01-10'},
    {'id': 2, 'name': 'Delhi Darbar', 'owner': 'Meena Sharma', 'city': 'Delhi', 'plan': 'order', 'is_active': 1, 'balance': 87.00, 'orders': 543, 'joined': '2025-03-22'},
    {'id': 3, 'name': 'The Coastal Kitchen', 'owner': 'Arjun Nair', 'city': 'Kochi', 'plan': 'trial', 'is_active': 1, 'balance': 0.0, 'orders': 28, 'joined': '2026-01-05'},
    {'id': 4, 'name': 'Punjabi Tadka', 'owner': 'Gurpreet Singh', 'city': 'Chandigarh', 'plan': 'trial', 'is_active': 0, 'balance': 0.0, 'orders': 5, 'joined': '2026-02-14'},
  ];

  final List<Map<String, dynamic>> _auditLog = [
    {'action': 'Activated restaurant: Spice Garden', 'target': 'Spice Garden (ID:1)', 'time': '2026-04-27 10:30'},
    {'action': 'Added wallet credit ₹500', 'target': 'Delhi Darbar (ID:2)', 'time': '2026-04-26 15:20'},
    {'action': 'Suspended restaurant', 'target': 'Punjabi Tadka (ID:4)', 'time': '2026-04-25 09:00'},
    {'action': 'Sent broadcast message', 'target': 'All Restaurants', 'time': '2026-04-24 14:00'},
    {'action': 'Plan changed to Annual', 'target': 'Spice Garden (ID:1)', 'time': '2026-04-20 11:00'},
  ];

  final List<Map<String, dynamic>> _messages = [];
  final _msgTitle = TextEditingController();
  final _msgBody = TextEditingController();
  String _msgType = 'info';
  String _msgPriority = 'normal';
  int? _msgTarget;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() { _tabs.dispose(); super.dispose(); }

  void _toggleStatus(Map<String, dynamic> r) {
    setState(() {
      r['is_active'] = r['is_active'] == 1 ? 0 : 1;
      _auditLog.insert(0, {
        'action': '${r['is_active'] == 1 ? 'Activated' : 'Suspended'} restaurant',
        'target': '${r['name']} (ID:${r['id']})',
        'time': DateTime.now().toString().substring(0, 16),
      });
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${r['name']} ${r['is_active'] == 1 ? 'activated' : 'suspended'}'), backgroundColor: r['is_active'] == 1 ? AppTheme.accent : AppTheme.red),
    );
  }

  void _openAddCredit(Map<String, dynamic> r) {
    final ctrl = TextEditingController();
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Add Credit: ${r['name']}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
        content: TextField(controller: ctrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Amount (₹)', prefixText: '₹ ')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              final amt = double.tryParse(ctrl.text) ?? 0;
              if (amt > 0) {
                setState(() {
                  r['balance'] = (r['balance'] as double) + amt;
                  _auditLog.insert(0, {'action': 'Added wallet credit ₹${NumberFormat('#,##0').format(amt)}', 'target': '${r['name']} (ID:${r['id']})', 'time': DateTime.now().toString().substring(0, 16)});
                });
              }
              Navigator.pop(context);
            },
            child: const Text('Add Credit'),
          ),
        ],
      ),
    );
  }

  void _sendMessage() {
    if (_msgTitle.text.isEmpty || _msgBody.text.isEmpty) return;
    setState(() {
      _messages.insert(0, {
        'title': _msgTitle.text.trim(),
        'body': _msgBody.text.trim(),
        'type': _msgType,
        'priority': _msgPriority,
        'target': _msgTarget == null ? 'All Restaurants' : _restaurants.firstWhere((r) => r['id'] == _msgTarget, orElse: () => {'name': 'Unknown'})['name'],
        'sent_at': DateTime.now().toString().substring(0, 16),
      });
      _auditLog.insert(0, {'action': 'Sent message: "${_msgTitle.text}"', 'target': _msgTarget == null ? 'All' : _restaurants.firstWhere((r) => r['id'] == _msgTarget, orElse: () => {'name': '?'})['name'], 'time': DateTime.now().toString().substring(0, 16)});
      _msgTitle.clear();
      _msgBody.clear();
    });
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Message sent'), backgroundColor: AppTheme.accent));
  }

  Color _planColor(String plan) {
    switch (plan) {
      case 'annual': return AppTheme.purple;
      case 'order': return AppTheme.blue;
      default: return AppTheme.text3;
    }
  }

  @override
  Widget build(BuildContext context) {
    final fmt = NumberFormat('#,##0', 'en_IN');
    final fmtD = NumberFormat('#,##0.00', 'en_IN');
    final totalRest = _restaurants.length;
    final activeRest = _restaurants.where((r) => r['is_active'] == 1).length;
    final totalOrders = _restaurants.fold<int>(0, (s, r) => s + (r['orders'] as int));

    return Scaffold(
      
      appBar: AppBar(
        title: Row(children: [
          Container(width: 28, height: 28, decoration: BoxDecoration(color: AppTheme.red.withOpacity(0.1), borderRadius: BorderRadius.circular(6)), child: Icon(Icons.admin_panel_settings, color: AppTheme.red, size: 16)),
           SizedBox(width: 8),
          const Text('Super Admin'),
        ]),
        bottom: TabBar(
          controller: _tabs,
          isScrollable: true,
          tabs: const [Tab(text: 'Restaurants'), Tab(text: 'Billing'), Tab(text: 'Messages'), Tab(text: 'Audit Log')],
          labelColor: AppTheme.primary,
          indicatorColor: AppTheme.primary,
        ),
      ),
      body: Column(
        children: [
          // Stats bar
          Container(
            color: Theme.of(context).colorScheme.surface,
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
            child: Row(
              children: [
                _MiniStat(label: 'Total', value: '$totalRest', color: AppTheme.primary),
                const SizedBox(width: 10),
                _MiniStat(label: 'Active', value: '$activeRest', color: AppTheme.accent),
                const SizedBox(width: 10),
                _MiniStat(label: 'Inactive', value: '${totalRest - activeRest}', color: AppTheme.red),
                const SizedBox(width: 10),
                _MiniStat(label: 'Orders', value: fmt.format(totalOrders), color: AppTheme.blue),
              ],
            ),
          ),

          Expanded(
            child: TabBarView(
              controller: _tabs,
              children: [
                // ── Restaurants Tab ────────────────────────────────────
                ListView.separated(
                  padding: const EdgeInsets.all(12),
                  itemCount: _restaurants.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (_, i) {
                    final r = _restaurants[i];
                    final isEnabled = r['is_active'] == 1;
                    return Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Theme.of(context).dividerColor),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              AvatarCircle(name: r['name'], color: _planColor(r['plan']), size: 44),
                              SizedBox(width: 12),
                              Expanded(
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Text(r['name'], style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: Theme.of(context).colorScheme.onSurface)),
                                  Text('${r['owner']} · ${r['city']}', style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38), fontSize: 12)),
                                ]),
                              ),
                              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                                StatusBadge(isEnabled ? 'active' : 'inactive'),
                                SizedBox(height: 4),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(color: _planColor(r['plan']).withOpacity(0.1), borderRadius: BorderRadius.circular(6)),
                                  child: Text(r['plan'].toUpperCase(), style: TextStyle(color: _planColor(r['plan']), fontSize: 9, fontWeight: FontWeight.w800)),
                                ),
                              ]),
                            ],
                          ),
                           SizedBox(height: 10),
                          Row(
                            children: [
                              _InfoChip(icon: Icons.receipt_long, label: '${fmt.format(r['orders'])} orders', color: AppTheme.blue),
                              const SizedBox(width: 8),
                              _InfoChip(icon: Icons.account_balance_wallet, label: '₹${fmtD.format(r['balance'])}', color: (r['balance'] as double) < 50 ? AppTheme.red : AppTheme.accent),
                              const SizedBox(width: 8),
                              _InfoChip(icon: Icons.calendar_today, label: r['joined'], color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38)),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(child: OutlinedButton.icon(
                                onPressed: () => _openAddCredit(r),
                                icon: const Icon(Icons.add, size: 14),
                                label: const Text('Add Credit', style: TextStyle(fontSize: 12)),
                                style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 6)),
                              )),
                              const SizedBox(width: 8),
                              Expanded(child: ElevatedButton.icon(
                                onPressed: () => _toggleStatus(r),
                                icon: Icon(isEnabled ? Icons.block : Icons.check_circle, size: 14),
                                label: Text(isEnabled ? 'Suspend' : 'Activate', style: const TextStyle(fontSize: 12)),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: isEnabled ? AppTheme.red : AppTheme.accent,
                                  padding: const EdgeInsets.symmetric(vertical: 6),
                                ),
                              )),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),

                // ── Billing Tab ────────────────────────────────────────
                ListView.separated(
                  padding: const EdgeInsets.all(12),
                  itemCount: _restaurants.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (_, i) {
                    final r = _restaurants[i];
                    final isLow = (r['balance'] as double) < 50;
                    return Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: isLow ? AppTheme.red.withOpacity(0.3) : AppTheme.border),
                      ),
                      child: Row(
                        children: [
                          AvatarCircle(name: r['name'], color: _planColor(r['plan']), size: 40),
                          SizedBox(width: 12),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(r['name'], style: TextStyle(fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.onSurface)),
                              Text('${r['plan'].toUpperCase()} · ${fmt.format(r['orders'])} orders', style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38), fontSize: 12)),
                            ]),
                          ),
                          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                            Text('₹${fmtD.format(r['balance'])}', style: TextStyle(fontWeight: FontWeight.w800, color: isLow ? AppTheme.red : AppTheme.accent, fontSize: 15)),
                            if (isLow) const Text('LOW BALANCE', style: TextStyle(color: AppTheme.red, fontSize: 9, fontWeight: FontWeight.w800)),
                          ]),
                          const SizedBox(width: 8),
                          ElevatedButton(
                            onPressed: () => _openAddCredit(r),
                            style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6), backgroundColor: AppTheme.primary),
                            child: const Text('+ Credit', style: TextStyle(fontSize: 11)),
                          ),
                        ],
                      ),
                    );
                  },
                ),

                // ── Messages Tab ───────────────────────────────────────
                SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Compose
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: Theme.of(context).dividerColor)),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Send Message', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                            const SizedBox(height: 12),
                            FormFieldWrapper(label: 'Recipient',
                              child: DropdownButtonFormField<int>(
                                value: _msgTarget,
                                items: [
                                  const DropdownMenuItem<int>(value: null, child: Text('📢 All Restaurants (Broadcast)')),
                                  ..._restaurants.map((r) => DropdownMenuItem<int>(value: (toIntOrNull(r['id']) ?? 0), child: Text(r['name']))),
                                ],
                                onChanged: (v) => setState(() => _msgTarget = v),
                                decoration: const InputDecoration(hintText: 'Select recipient'),
                              ),
                            ),
                            Row(children: [
                              Expanded(child: FormFieldWrapper(label: 'Type',
                                child: DropdownButtonFormField<String>(
                                  value: _msgType,
                                  items: const [
                                    DropdownMenuItem(value: 'info', child: Text('ℹ️ Info')),
                                    DropdownMenuItem(value: 'warning', child: Text('⚠️ Warning')),
                                    DropdownMenuItem(value: 'alert', child: Text('🚨 Alert')),
                                    DropdownMenuItem(value: 'billing', child: Text('💳 Billing')),
                                  ],
                                  onChanged: (v) => setState(() => _msgType = v!),
                                ))),
                              const SizedBox(width: 12),
                              Expanded(child: FormFieldWrapper(label: 'Priority',
                                child: DropdownButtonFormField<String>(
                                  value: _msgPriority,
                                  items: const [
                                    DropdownMenuItem(value: 'normal', child: Text('Normal')),
                                    DropdownMenuItem(value: 'high', child: Text('High')),
                                    DropdownMenuItem(value: 'urgent', child: Text('🔴 Urgent')),
                                  ],
                                  onChanged: (v) => setState(() => _msgPriority = v!),
                                ))),
                            ]),
                            FormFieldWrapper(label: 'Title', required: true,
                              child: TextField(controller: _msgTitle, decoration: const InputDecoration(hintText: 'Message title'))),
                            FormFieldWrapper(label: 'Message', required: true,
                              child: TextField(controller: _msgBody, maxLines: 3, decoration: const InputDecoration(hintText: 'Write your message here…'))),
                            SizedBox(width: double.infinity, child: ElevatedButton.icon(onPressed: _sendMessage, icon: const Icon(Icons.send, size: 16), label: const Text('Send Message'))),
                          ],
                        ),
                      ),

                      if (_messages.isNotEmpty) ...[
                        const SizedBox(height: 20),
                        const Text('Sent Messages', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                        const SizedBox(height: 10),
                        ..._messages.map((m) {
                          final typeColors = {'info': AppTheme.blue, 'warning': AppTheme.yellow, 'alert': AppTheme.red, 'billing': AppTheme.purple};
                          final color = typeColors[m['type']] ?? AppTheme.text3;
                          return Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface, borderRadius: BorderRadius.circular(10), border: Border.all(color: Theme.of(context).dividerColor)),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Row(children: [
                                Container(padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3), decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(4)), child: Text(m['type'].toUpperCase(), style: TextStyle(color: color, fontSize: 9, fontWeight: FontWeight.w800))),
                                SizedBox(width: 6),
                                Text(m['priority'].toUpperCase(), style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38), fontSize: 9)),
                                const Spacer(),
                                Text(m['sent_at'], style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38), fontSize: 10)),
                              ]),
                              SizedBox(height: 6),
                              Text(m['title'], style: const TextStyle(fontWeight: FontWeight.w700)),
                              Text(m['body'], style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6), fontSize: 12)),
                              SizedBox(height: 4),
                              Text('To: ${m['target']}', style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38), fontSize: 11)),
                            ]),
                          );
                        }),
                      ],
                    ],
                  ),
                ),

                // ── Audit Log Tab ──────────────────────────────────────
                _auditLog.isEmpty
                    ? const EmptyState(message: 'No audit entries yet', icon: Icons.history)
                    : ListView.separated(
                        padding: const EdgeInsets.all(12),
                        itemCount: _auditLog.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 6),
                        itemBuilder: (_, i) {
                          final log = _auditLog[i];
                          return Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface, borderRadius: BorderRadius.circular(10), border: Border.all(color: Theme.of(context).dividerColor)),
                            child: Row(
                              children: [
                                Container(width: 8, height: 8, decoration: const BoxDecoration(color: AppTheme.primary, shape: BoxShape.circle)),
                                SizedBox(width: 10),
                                Expanded(
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Text(log['action'], style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                                    Text('Target: ${log['target']}', style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38), fontSize: 11)),
                                  ]),
                                ),
                                Text(log['time'], style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38), fontSize: 10)),
                              ],
                            ),
                          );
                        },
                      ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  final String label, value;
  final Color color;

  const _MiniStat({required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(color: color.withOpacity(0.08), borderRadius: BorderRadius.circular(8), border: Border.all(color: color.withOpacity(0.2))),
        child: Column(
          children: [
            Text(value, style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 18)),
            Text(label, style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38), fontSize: 10)),
          ],
        ),
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _InfoChip({required this.icon, required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: color.withOpacity(0.08), borderRadius: BorderRadius.circular(6)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, color: color, size: 12),
        const SizedBox(width: 4),
        Text(label, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w600)),
      ]),
    );
  }
}
