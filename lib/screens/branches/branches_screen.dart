import 'package:flutter/material.dart';
import '../../utils/theme.dart';
import '../../widgets/shared_widgets.dart';
import '../../services/api_service.dart';

class BranchesScreen extends StatefulWidget {
  const BranchesScreen({super.key});
  @override
  State<BranchesScreen> createState() => _BranchesScreenState();
}

class _BranchesScreenState extends State<BranchesScreen> {
  bool _loading = true;
  String? _error;
  List<dynamic> _branches = [];
  int _activeId = 0;
  int _rootId = 0;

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
      final res = await ApiService.instance.get('/branches');
      final data = res['data'] as Map<String, dynamic>;
      setState(() {
        _branches = data['branches'] as List<dynamic>? ?? [];
        _activeId = (data['active_id'] as num?)?.toInt() ?? 0;
        _rootId = (data['root_id'] as num?)?.toInt() ?? 0;
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _switchBranch(Map<String, dynamic> branch) async {
    final id = (branch['id'] as num).toInt();
    if (id == _activeId) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Switch Branch',
            style: TextStyle(fontWeight: FontWeight.w800)),
        content: Text('Switch to ${branch['name']}?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Switch')),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      final res = await ApiService.instance.post('/branches/$id/switch', {});
      final newToken = res['data']?['token'] as String?;
      if (newToken != null) {
        await ApiService.instance.updateToken(newToken);
        setState(() => _activeId = id);
        if (mounted)
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text('Switched to ${branch['name']}'),
              backgroundColor: AppTheme.accent));
      }
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(e.toString()), backgroundColor: AppTheme.red));
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppTheme.surfaceDark : AppTheme.surface;
    final bg = isDark ? AppTheme.backgroundDark : AppTheme.background;
    final border = isDark ? AppTheme.borderDark : AppTheme.border;
    final t1 = isDark ? AppTheme.text1Dark : AppTheme.text1;
    final t3 = isDark ? AppTheme.text3Dark : AppTheme.text3;

    final active = _branches.where((b) => b['is_active'] == 1).length;
    final inactive = _branches.length - active;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Branches'),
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
              : Column(children: [
                  // Stats
                  Container(
                    color: surface,
                    padding: const EdgeInsets.all(16),
                    child: Row(children: [
                      StatCard(
                          label: 'Total',
                          value: '${_branches.length}',
                          icon: Icons.store,
                          color: AppTheme.primary),
                      const SizedBox(width: 10),
                      StatCard(
                          label: 'Active',
                          value: '$active',
                          icon: Icons.check_circle_outline,
                          color: AppTheme.accent),
                      const SizedBox(width: 10),
                      StatCard(
                          label: 'Inactive',
                          value: '$inactive',
                          icon: Icons.cancel_outlined,
                          color: AppTheme.red),
                    ]),
                  ),
                  // List
                  Expanded(
                    child: _branches.isEmpty
                        ? const EmptyState(
                            message: 'No branches found',
                            icon: Icons.store_outlined)
                        : RefreshIndicator(
                            onRefresh: _load,
                            child: ListView.separated(
                              padding: const EdgeInsets.all(12),
                              itemCount: _branches.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 8),
                              itemBuilder: (_, i) {
                                final b = _branches[i] as Map<String, dynamic>;
                                final id = (b['id'] as num).toInt();
                                final isActive = id == _activeId;
                                final isRoot = id == _rootId;
                                final isEnabled = b['is_active'] == 1;

                                return Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: surface,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color:
                                          isActive ? AppTheme.primary : border,
                                      width: isActive ? 2 : 1,
                                    ),
                                  ),
                                  child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(children: [
                                          Container(
                                            width: 44,
                                            height: 44,
                                            decoration: BoxDecoration(
                                              color: isActive
                                                  ? AppTheme.primary
                                                      .withOpacity(0.1)
                                                  : bg,
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                            ),
                                            child: Icon(
                                              isRoot ? Icons.star : Icons.store,
                                              color: isActive
                                                  ? AppTheme.primary
                                                  : t3,
                                              size: 22,
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                              child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                Row(children: [
                                                  Flexible(
                                                      child: Text(
                                                          b['name']
                                                                  as String? ??
                                                              '',
                                                          style: TextStyle(
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w700,
                                                              color: t1))),
                                                  if (isRoot) ...[
                                                    const SizedBox(width: 6),
                                                    Container(
                                                      padding: const EdgeInsets
                                                          .symmetric(
                                                          horizontal: 6,
                                                          vertical: 2),
                                                      decoration: BoxDecoration(
                                                          color: AppTheme.yellow
                                                              .withOpacity(
                                                                  0.15),
                                                          borderRadius:
                                                              BorderRadius
                                                                  .circular(4)),
                                                      child: const Text('HEAD',
                                                          style: TextStyle(
                                                              color: AppTheme
                                                                  .yellow,
                                                              fontSize: 9,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w800)),
                                                    ),
                                                  ],
                                                  if (isActive) ...[
                                                    const SizedBox(width: 6),
                                                    Container(
                                                      padding: const EdgeInsets
                                                          .symmetric(
                                                          horizontal: 6,
                                                          vertical: 2),
                                                      decoration: BoxDecoration(
                                                          color: AppTheme.accent
                                                              .withOpacity(0.1),
                                                          borderRadius:
                                                              BorderRadius
                                                                  .circular(4)),
                                                      child: const Text(
                                                          'CURRENT',
                                                          style: TextStyle(
                                                              color: AppTheme
                                                                  .accent,
                                                              fontSize: 9,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w800)),
                                                    ),
                                                  ],
                                                ]),
                                                Text(
                                                  [
                                                    b['branch_code'],
                                                    b['city'],
                                                    b['phone']
                                                  ]
                                                      .where((v) =>
                                                          v != null &&
                                                          v
                                                              .toString()
                                                              .isNotEmpty)
                                                      .join(' · '),
                                                  style: TextStyle(
                                                      color: t3, fontSize: 11),
                                                ),
                                              ])),
                                          StatusBadge(isEnabled
                                              ? 'active'
                                              : 'inactive'),
                                        ]),
                                        if (!isActive && isEnabled) ...[
                                          const SizedBox(height: 10),
                                          SizedBox(
                                            width: double.infinity,
                                            child: OutlinedButton.icon(
                                              onPressed: () => _switchBranch(b),
                                              icon: const Icon(Icons.swap_horiz,
                                                  size: 16),
                                              label: const Text(
                                                  'Switch to this branch'),
                                              style: OutlinedButton.styleFrom(
                                                  padding: const EdgeInsets
                                                      .symmetric(vertical: 8)),
                                            ),
                                          ),
                                        ],
                                      ]),
                                );
                              },
                            ),
                          ),
                  ),
                ]),
    );
  }
}
