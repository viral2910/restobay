import 'package:flutter/material.dart';
import 'package:restaurant_manager/screens/kot/kot_screen.dart';
import 'screens/dashboard/dashboard_screen.dart';
import 'screens/pos/new_order_screen.dart';
import 'screens/orders/orders_screen.dart';
import 'screens/tables/tables_screen.dart';
import 'screens/menu/menuManagement.dart' show MenuManagementScreen;
import 'screens/addons/addon_groups_screen.dart';
import 'screens/customers/customers_screen.dart';
import 'screens/inventory/inventory_screen.dart';
import 'screens/vendors/vendors_screen.dart';
import 'screens/vendors/purchase_orders_screen.dart';
import 'screens/reports/reports_screen.dart';
import 'screens/settings/settings_screen.dart';
import 'screens/staff/staff_screen.dart';
import 'screens/billing/billing_screen.dart';
import 'screens/qr/qr_screen.dart';
import 'screens/branches/branches_screen.dart';
import 'screens/superadmin/superadmin_screen.dart';
import 'services/api_service.dart';
import 'screens/auth/login_screen.dart';
import 'utils/theme.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});
  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _current = 0;
  bool _showMore = false;

  static const _allDefs = [
    _NavDef('Overview', Icons.dashboard_rounded, Icons.dashboard_outlined,
        'Dashboard', null),
    _NavDef('Operations', Icons.receipt_long_rounded,
        Icons.receipt_long_outlined, 'Orders', 'orders'),
    _NavDef('Operations', Icons.kitchen_rounded, Icons.kitchen_outlined,
        'Kitchen (KOT)', 'orders'),
    _NavDef('Operations', Icons.table_restaurant_rounded,
        Icons.table_restaurant_outlined, 'Tables', 'tables'),
    _NavDef('Catalogue', Icons.restaurant_menu_rounded,
        Icons.restaurant_menu_outlined, 'Menu', 'menu'),
    _NavDef('Catalogue', Icons.playlist_add_rounded,
        Icons.playlist_add_outlined, 'Addon Groups', 'menu'),
    _NavDef('Catalogue', Icons.people_rounded, Icons.people_outline,
        'Customers', 'customers'),
    _NavDef('Supply Chain', Icons.inventory_2_rounded,
        Icons.inventory_2_outlined, 'Inventory', 'inventory'),
    _NavDef('Supply Chain', Icons.store_rounded, Icons.store_outlined,
        'Vendors', 'inventory'),
    _NavDef('Supply Chain', Icons.receipt_rounded, Icons.receipt_outlined,
        'Purchase Orders', 'inventory'),
    _NavDef('Analytics', Icons.bar_chart_rounded, Icons.bar_chart_outlined,
        'Reports', 'reports'),
    _NavDef('Settings', Icons.settings_rounded, Icons.settings_outlined,
        'Settings', 'owner+'),
    _NavDef('Settings', Icons.badge_rounded, Icons.badge_outlined,
        'Staff & Roles', 'owner+'),
    _NavDef('Settings', Icons.credit_card_rounded, Icons.credit_card_outlined,
        'Billing', 'owner+'),
    _NavDef('Settings', Icons.account_tree_rounded, Icons.account_tree_outlined,
        'Branches', 'owner+'),
    _NavDef('Settings', Icons.qr_code_2_rounded, Icons.qr_code_outlined,
        'QR Codes', 'owner+'),
    _NavDef('Super Admin', Icons.admin_panel_settings_rounded,
        Icons.admin_panel_settings_outlined, 'Super Admin', 'super_admin'),
  ];

  static const _allScreens = [
    DashboardScreen(),
    OrdersScreen(),
    KotScreen(),
    TablesScreen(),
    MenuManagementScreen(),
    AddonGroupsScreen(),
    CustomersScreen(),
    InventoryScreen(),
    VendorsScreen(),
    PurchaseOrdersScreen(),
    ReportsScreen(),
    SettingsScreen(),
    StaffScreen(),
    BillingScreen(),
    BranchesScreen(),
    QrScreen(),
    SuperAdminScreen(),
  ];

  late List<_NavDef> _navItems;
  late List<Widget> _screens;
  static const _bottomLabels = ['Dashboard', 'Orders', 'Kitchen (KOT)'];

  @override
  void initState() {
    super.initState();
    _buildFilteredNav();
  }

  void _buildFilteredNav() {
    final user = ApiService.instance.currentUser;
    final role = user?['role'] as String? ?? 'admin';
    final modules = List<String>.from(user?['allowed_modules'] ?? []);
    _navItems = [];
    _screens = [];
    for (var i = 0; i < _allDefs.length; i++) {
      if (_isVisible(_allDefs[i].module, role, modules)) {
        _navItems.add(_allDefs[i]);
        _screens.add(_allScreens[i]);
      }
    }
  }

  bool _isVisible(String? module, String role, List<String> modules) {
    if (module == null) return true;
    if (module == 'super_admin') return role == 'super_admin';
    if (module == 'owner+') return role == 'owner' || role == 'super_admin';
    if (role == 'owner' || role == 'super_admin') return true;
    return modules.contains(module);
  }

  int _idxOf(String label) => _navItems.indexWhere((n) => n.label == label);

  List<_Section> get _sections {
    final map = <String, List<_NavDef>>{};
    for (final item in _navItems)
      map.putIfAbsent(item.section, () => []).add(item);
    return map.entries.map((e) => _Section(e.key, e.value)).toList();
  }

  List<_NavDef> get _moreItems =>
      _navItems.where((n) => !_bottomLabels.contains(n.label)).toList();

  void _openPOS() => Navigator.push(
      context, MaterialPageRoute(builder: (_) => const NewOrderScreen()));
  void _selectFromMore(int idx) => setState(() {
        _current = idx;
        _showMore = false;
      });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final navBg = isDark ? AppTheme.surfaceDark : AppTheme.surface;
    final navBorder = isDark ? AppTheme.borderDark : AppTheme.border;

    return LayoutBuilder(builder: (context, constraints) {
      final wide = constraints.maxWidth >= 768;
      final extended = constraints.maxWidth >= 1100;

      if (wide) {
        return Scaffold(
          body: Row(children: [
            SizedBox(
              width: extended ? 220 : 72,
              child: _SideRail(
                sections: _sections,
                allItems: _navItems,
                current: _current,
                extended: extended,
                onSelect: (i) => setState(() {
                  _current = i;
                  _showMore = false;
                }),
                onPOS: _openPOS,
              ),
            ),
            const VerticalDivider(width: 1),
            Expanded(child: _screens[_current]),
          ]),
        );
      }

      final dashIdx = _idxOf('Dashboard');
      final ordersIdx = _idxOf('Orders');
      final kitchenIdx = _idxOf('Kitchen (KOT)');
      final isDash = _current == dashIdx && !_showMore;
      final isOrders = _current == ordersIdx && !_showMore;
      final isKitchen = _current == kitchenIdx && !_showMore;

      return Scaffold(
        body: _showMore
            ? _MoreGrid(
                navItems: _navItems,
                moreItems: _moreItems,
                current: _current,
                onSelect: _selectFromMore)
            : _screens[_current],
        bottomNavigationBar: Container(
          decoration: BoxDecoration(
            color: navBg,
            border: Border(top: BorderSide(color: navBorder)),
            boxShadow: [
              BoxShadow(
                  color: Colors.black.withOpacity(0.06),
                  blurRadius: 8,
                  offset: const Offset(0, -2))
            ],
          ),
          child: SafeArea(
            child: SizedBox(
              height: 60,
              child: Row(children: [
                Expanded(
                    child: _BottomItem(
                  icon: isDash
                      ? Icons.dashboard_rounded
                      : Icons.dashboard_outlined,
                  label: 'Dashboard',
                  selected: isDash,
                  onTap: () {
                    if (dashIdx >= 0)
                      setState(() {
                        _current = dashIdx;
                        _showMore = false;
                      });
                  },
                )),
                Expanded(
                    child: _BottomItem(
                  icon: isOrders
                      ? Icons.receipt_long_rounded
                      : Icons.receipt_long_outlined,
                  label: 'Orders',
                  selected: isOrders,
                  onTap: () {
                    if (ordersIdx >= 0)
                      setState(() {
                        _current = ordersIdx;
                        _showMore = false;
                      });
                  },
                )),
                GestureDetector(
                  onTap: _openPOS,
                  child: Container(
                    width: 56,
                    margin:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                          colors: [Color(0xFFEA6500), Color(0xFF8B5CF6)]),
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: [
                        BoxShadow(
                            color: AppTheme.primary.withOpacity(0.35),
                            blurRadius: 8,
                            offset: const Offset(0, 3))
                      ],
                    ),
                    child: const Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.point_of_sale,
                              color: Colors.white, size: 20),
                          SizedBox(height: 2),
                          Text('POS',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 9,
                                  fontWeight: FontWeight.w800)),
                        ]),
                  ),
                ),
                Expanded(
                    child: _BottomItem(
                  icon: isKitchen
                      ? Icons.kitchen_rounded
                      : Icons.kitchen_outlined,
                  label: 'Kitchen',
                  selected: isKitchen,
                  onTap: () {
                    if (kitchenIdx >= 0)
                      setState(() {
                        _current = kitchenIdx;
                        _showMore = false;
                      });
                  },
                )),
                Expanded(
                    child: _BottomItem(
                  icon: _showMore
                      ? Icons.grid_view_rounded
                      : Icons.grid_view_outlined,
                  label: 'More',
                  selected: _showMore,
                  onTap: () => setState(() => _showMore = !_showMore),
                )),
              ]),
            ),
          ),
        ),
      );
    });
  }
}

// ── More Screen ───────────────────────────────────────────────────────────
class _MoreGrid extends StatelessWidget {
  final List<_NavDef> navItems;
  final List<_NavDef> moreItems;
  final int current;
  final ValueChanged<int> onSelect;

  const _MoreGrid(
      {required this.navItems,
      required this.moreItems,
      required this.current,
      required this.onSelect});

  List<_Section> get _sections {
    final map = <String, List<_NavDef>>{};
    for (final item in moreItems)
      map.putIfAbsent(item.section, () => []).add(item);
    return map.entries.map((e) => _Section(e.key, e.value)).toList();
  }

  @override
  Widget build(BuildContext context) {
    final user = ApiService.instance.currentUser;
    final name = user?['name'] as String? ?? '';
    final role = user?['role'] as String? ?? '';
    final top = MediaQuery.of(context).padding.top;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppTheme.backgroundDark : AppTheme.background;
    final t1 = isDark ? AppTheme.text1Dark : AppTheme.text1;
    final t2 = isDark ? AppTheme.text2Dark : AppTheme.text2;
    final t3 = isDark ? AppTheme.text3Dark : AppTheme.text3;
    final div = isDark ? AppTheme.borderDark : AppTheme.border;

    return Container(
      color: bg,
      child: Column(children: [
        // Header
        Container(
          width: double.infinity,
          padding: EdgeInsets.fromLTRB(16, top + 10, 16, 10),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFFEA6500), Color(0xFF8B5CF6)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Row(children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(8)),
              child: const Icon(Icons.local_fire_department,
                  color: Colors.white, size: 18),
            ),
            const SizedBox(width: 10),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                  const Text('HungerFuel',
                      style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 15)),
                  Text('$name · $role',
                      style:
                          const TextStyle(color: Colors.white70, fontSize: 11)),
                ])),
            ValueListenableBuilder<ThemeMode>(
              valueListenable: ThemeNotifier.instance,
              builder: (_, mode, __) => GestureDetector(
                onTap: ThemeNotifier.instance.toggle,
                child: Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(8)),
                  child: Icon(
                      mode == ThemeMode.dark
                          ? Icons.light_mode_rounded
                          : Icons.dark_mode_rounded,
                      color: Colors.white,
                      size: 18),
                ),
              ),
            ),
            const SizedBox(width: 8),
            GestureDetector(
              onTap: () async {
                final confirm = await showDialog<bool>(
                  context: context,
                  builder: (_) => AlertDialog(
                    title: const Text('Logout',
                        style: TextStyle(fontWeight: FontWeight.w800)),
                    content: const Text('Are you sure you want to logout?'),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(context, false),
                          child: const Text('Cancel')),
                      ElevatedButton(
                        onPressed: () => Navigator.pop(context, true),
                        style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.red),
                        child: const Text('Logout'),
                      ),
                    ],
                  ),
                );
                if (confirm == true) {
                  await ApiService.instance.logout();
                  if (context.mounted) {
                    Navigator.of(context).pushAndRemoveUntil(
                      MaterialPageRoute(builder: (_) => const LoginScreen()),
                      (route) => false,
                    );
                  }
                }
              },
              child: Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(8)),
                child: const Icon(Icons.logout_rounded,
                    color: Colors.white, size: 18),
              ),
            ),
          ]),
        ),

        // List
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(vertical: 8),
            children: _sections
                .expand((section) => [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                        child: Text(section.title.toUpperCase(),
                            style: TextStyle(
                                color: t3,
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.8)),
                      ),
                      ...section.items.map((item) {
                        final idx = navItems.indexOf(item);
                        final sel = current == idx;
                        return InkWell(
                          onTap: () => onSelect(idx),
                          child: Container(
                            color: sel
                                ? AppTheme.primary.withOpacity(0.07)
                                : Colors.transparent,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 13),
                            child: Row(children: [
                              Icon(sel ? item.filled : item.outlined,
                                  color: sel ? AppTheme.primary : t2, size: 22),
                              const SizedBox(width: 16),
                              Expanded(
                                  child: Text(item.label,
                                      style: TextStyle(
                                          fontSize: 15,
                                          fontWeight: sel
                                              ? FontWeight.w700
                                              : FontWeight.w400,
                                          color: sel ? AppTheme.primary : t1))),
                              Icon(Icons.chevron_right,
                                  color: sel ? AppTheme.primary : t3, size: 18),
                            ]),
                          ),
                        );
                      }),
                      Divider(height: 1, indent: 54, color: div),
                    ])
                .toList(),
          ),
        ),
      ]),
    );
  }
}

// ── Side rail ─────────────────────────────────────────────────────────────
class _SideRail extends StatelessWidget {
  final List<_Section> sections;
  final List<_NavDef> allItems;
  final int current;
  final bool extended;
  final ValueChanged<int> onSelect;
  final VoidCallback onPOS;

  const _SideRail(
      {required this.sections,
      required this.allItems,
      required this.current,
      required this.extended,
      required this.onSelect,
      required this.onPOS});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppTheme.surfaceDark : AppTheme.surface;
    final t1 = isDark ? AppTheme.text1Dark : AppTheme.text1;
    final t2 = isDark ? AppTheme.text2Dark : AppTheme.text2;
    final t3 = isDark ? AppTheme.text3Dark : AppTheme.text3;

    return Container(
      color: bg,
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 16, 12, 8),
          child: Row(children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                    colors: [Color(0xFFEA6500), Color(0xFF8B5CF6)]),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.local_fire_department,
                  color: Colors.white, size: 20),
            ),
            if (extended) ...[
              const SizedBox(width: 8),
              Expanded(
                  child: Text('HungerFuel',
                      style: TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 13,
                          color: t1))),
            ],
          ]),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: GestureDetector(
            onTap: onPOS,
            child: Container(
              padding: extended
                  ? const EdgeInsets.symmetric(horizontal: 12, vertical: 10)
                  : const EdgeInsets.all(10),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                    colors: [Color(0xFFEA6500), Color(0xFF8B5CF6)]),
                borderRadius: BorderRadius.circular(10),
                boxShadow: [
                  BoxShadow(
                      color: AppTheme.primary.withOpacity(0.25),
                      blurRadius: 6,
                      offset: const Offset(0, 2))
                ],
              ),
              child: extended
                  ? const Row(children: [
                      Icon(Icons.point_of_sale, color: Colors.white, size: 18),
                      SizedBox(width: 8),
                      Expanded(
                          child: Text('New Order',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12))),
                    ])
                  : const Icon(Icons.point_of_sale,
                      color: Colors.white, size: 20),
            ),
          ),
        ),
        Divider(
            height: 8, color: isDark ? AppTheme.borderDark : AppTheme.border),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(vertical: 4),
            children: sections
                .expand((section) => [
                      if (extended)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(12, 12, 12, 2),
                          child: Text(section.title.toUpperCase(),
                              style: TextStyle(
                                  color: t3,
                                  fontSize: 9,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.8)),
                        ),
                      ...section.items.map((item) {
                        final idx = allItems.indexOf(item);
                        final sel = current == idx;
                        return Tooltip(
                          message: extended ? '' : item.label,
                          child: GestureDetector(
                            onTap: () => onSelect(idx),
                            child: Container(
                              margin: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 1),
                              padding: extended
                                  ? const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 8)
                                  : const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: sel
                                    ? AppTheme.primary.withOpacity(0.1)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: extended
                                  ? Row(children: [
                                      Icon(sel ? item.filled : item.outlined,
                                          color: sel ? AppTheme.primary : t2,
                                          size: 18),
                                      const SizedBox(width: 10),
                                      Expanded(
                                          child: Text(item.label,
                                              style: TextStyle(
                                                  color: sel
                                                      ? AppTheme.primary
                                                      : t1,
                                                  fontWeight: sel
                                                      ? FontWeight.w700
                                                      : FontWeight.w400,
                                                  fontSize: 13))),
                                    ])
                                  : Icon(sel ? item.filled : item.outlined,
                                      color: sel ? AppTheme.primary : t2,
                                      size: 20),
                            ),
                          ),
                        );
                      }),
                    ])
                .toList(),
          ),
        ),
      ]),
    );
  }
}

// ── Data classes ──────────────────────────────────────────────────────────
class _NavDef {
  final String section;
  final IconData filled, outlined;
  final String label;
  final String? module;
  const _NavDef(
      this.section, this.filled, this.outlined, this.label, this.module);
}

class _Section {
  final String title;
  final List<_NavDef> items;
  const _Section(this.title, this.items);
}

class _BottomItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _BottomItem(
      {required this.icon,
      required this.label,
      required this.selected,
      required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final t3 = isDark ? AppTheme.text3Dark : AppTheme.text3;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, color: selected ? AppTheme.primary : t3, size: 22),
          const SizedBox(height: 2),
          Text(label,
              style: TextStyle(
                  color: selected ? AppTheme.primary : t3,
                  fontSize: 10,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w400)),
        ]),
      ),
    );
  }
}
