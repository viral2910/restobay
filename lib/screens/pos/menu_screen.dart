import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../utils/theme.dart';
import '../../widgets/shared_widgets.dart';
import '../../services/api_service.dart';
import '../../utils/safe_convert.dart';
import 'cart_screen.dart';

class MenuScreen extends StatefulWidget {
  final int? tableId;
  final String tableName;
  final String orderType;

  const MenuScreen({
    super.key,
    this.tableId,
    required this.tableName,
    required this.orderType,
  });

  @override
  State<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends State<MenuScreen> {
  final _api = ApiService.instance;
  final _fmt = NumberFormat('#,##0.00', 'en_IN');
  final _searchCtrl = TextEditingController();

  List<Map<String, dynamic>> _categories = [];
  List<Map<String, dynamic>> _menuItems = [];
  List<Map<String, dynamic>> _filteredMenu = [];
  List<Map<String, dynamic>> _allAddonGroups = [];

  // cart: itemId -> CartEntry
  final Map<int, CartEntry> _cart = {};
  int? _catFilter;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
    _searchCtrl.addListener(_filterMenu);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final results = await Future.wait([
        _api.getCategories(),
        _api.getMenuItems(),
      ]);
      _categories = List<Map<String, dynamic>>.from(asList(results[0]));
      _menuItems = List<Map<String, dynamic>>.from(asList(results[1]));
      _filterMenu();
    } catch (e) {
      if (mounted) _showErr('Failed to load menu: $e');
    }
    setState(() => _loading = false);
  }

  void _filterMenu() {
    var list = _menuItems
        .where((i) => i['is_available'] == 1 || i['is_available'] == true)
        .toList();
    if (_catFilter != null) {
      list = list
          .where((i) => toIntOrNull(i['category_id']) == _catFilter)
          .toList();
    }
    final q = _searchCtrl.text.trim().toLowerCase();
    if (q.isNotEmpty) {
      list = list
          .where((i) => (i['name'] as String? ?? '').toLowerCase().contains(q))
          .toList();
    }
    setState(() => _filteredMenu = list);
  }

  void _showErr(String m) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(m), backgroundColor: AppTheme.red));

  int get _cartCount => _cart.values.fold(0, (s, e) => s + e.qty);
  double get _cartTotal => _cart.entries.fold(0.0, (s, e) {
        final item =
            _menuItems.firstWhere((i) => i['id'] == e.key, orElse: () => {});
        if (item.isEmpty) return s;
        final base = e.value.variantPrice > 0
            ? e.value.variantPrice
            : toDouble(item['base_price'] ?? item['price']);
        final addonExtra =
            e.value.addons.fold<double>(0, (a, o) => a + toDouble(o['price']));
        return s + (base + addonExtra) * e.value.qty;
      });

  // ── Tap item — inject addon groups then push full screen ────────────
  void _onItemTap(Map<String, dynamic> item) async {
    final itemId = toIntOrNull(item['id']);
    if (itemId == null) return;

    Map<String, dynamic> detail = item;
    try {
      final res = await _api.getMenuItem(itemId);
      if (res is Map) {
        final d = res['data'] ?? res;
        if (d is Map<String, dynamic>) detail = d;
      }
    } catch (_) {}

    if (!mounted) return;

    final result = await Navigator.push<CartEntry>(
      context,
      MaterialPageRoute(
        builder: (_) => _ItemDetailScreen(
          item: detail,
          fmt: _fmt,
          existing: _cart[itemId],
        ),
      ),
    );

    if (result != null) {
      setState(() {
        if (result.qty <= 0) {
          _cart.remove(itemId);
        } else {
          _cart[itemId] = result;
        }
      });
    }
  }

  void _openCart() {
    // Convert CartEntry map → simple int map for CartScreen
    final simpleCart = <int, int>{
      for (final e in _cart.entries) e.key: e.value.qty,
    };

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CartScreen(
          tableId: widget.tableId,
          tableName: widget.tableName,
          orderType: widget.orderType,
          cart: simpleCart,
          menuItems: _menuItems,
          cartEntries: _cart, // pass full entries with variant+addons
        ),
      ),
    ).then((result) {
      if (result == true) Navigator.pop(context);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      
      appBar: AppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(widget.tableName,
              style:
                  const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          Text(widget.orderType.replaceAll('_', ' ').toUpperCase(),
              style: TextStyle(fontSize: 10, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38))),
        ]),
      ),
      floatingActionButton: _cartCount == 0
          ? null
          : FloatingActionButton.extended(
              heroTag: 'menu_cart_fab',
              onPressed: _openCart,
              backgroundColor: AppTheme.primary,
              icon:
                  const Icon(Icons.shopping_cart_outlined, color: Colors.white),
              label: Text(
                '$_cartCount item${_cartCount == 1 ? '' : 's'}  •  ₹${_fmt.format(_cartTotal)}',
                style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 13),
              ),
            ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(children: [
              // Search
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
                child: AppSearchBar(
                  controller: _searchCtrl,
                  hint: 'Search menu…',
                  onClear: () {
                    _searchCtrl.clear();
                    _filterMenu();
                  },
                ),
              ),
              // Category chips
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                child: Row(children: [
                  _CatChip(
                      label: 'All',
                      selected: _catFilter == null,
                      onTap: () {
                        setState(() => _catFilter = null);
                        _filterMenu();
                      }),
                  ..._categories.map((c) => _CatChip(
                        label: c['name'] ?? '',
                        selected: _catFilter == toIntOrNull(c['id']),
                        onTap: () {
                          setState(() => _catFilter = toIntOrNull(c['id']));
                          _filterMenu();
                        },
                      )),
                ]),
              ),
              // Grid
              Expanded(
                child: _filteredMenu.isEmpty
                    ? const EmptyState(
                        message: 'No items found',
                        icon: Icons.restaurant_menu_outlined)
                    : GridView.builder(
                        padding: EdgeInsets.fromLTRB(
                            12, 0, 12, _cartCount > 0 ? 90 : 12),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                          childAspectRatio: 0.78,
                          crossAxisSpacing: 10,
                          mainAxisSpacing: 10,
                        ),
                        itemCount: _filteredMenu.length,
                        itemBuilder: (_, i) {
                          final item = _filteredMenu[i];
                          final id = toIntOrNull(item['id']) ?? 0;
                          final entry = _cart[id];
                          final inCart = (entry?.qty ?? 0) > 0;
                          final isVeg =
                              (item['food_type'] ?? item['type']) != 'non_veg';
                          final hasVariants =
                              (item['variants'] as List? ?? []).isNotEmpty;
                          final variants = List<Map<String, dynamic>>.from(
                              (item['variants'] as List? ?? [])
                                  .whereType<Map>());
                          final displayPrice = hasVariants &&
                                  variants.isNotEmpty
                              ? variants
                                  .map((v) => toDouble(v['price']))
                                  .reduce((a, b) => a < b ? a : b)
                              : toDouble(item['base_price'] ?? item['price']);

                          return GestureDetector(
                            onTap: () => _onItemTap(item),
                            child: Container(
                              decoration: BoxDecoration(
                                color: inCart
                                    ? AppTheme.primary.withValues(alpha: 0.05)
                                    : AppTheme.surface,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: inCart
                                      ? AppTheme.primary
                                      : AppTheme.border,
                                  width: inCart ? 2 : 1,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.04),
                                    blurRadius: 6,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // Image with overlaid badges
                                  ClipRRect(
                                    borderRadius: const BorderRadius.only(
                                      topLeft: Radius.circular(11),
                                      topRight: Radius.circular(11),
                                    ),
                                    child: Stack(
                                      children: [
                                        _MenuItemImage(
                                          imageUrl:
                                              item['image_url'] as String?,
                                          height: 82,
                                        ),
                                        // Veg / non-veg dot
                                        Positioned(
                                          top: 6,
                                          left: 6,
                                          child: Container(
                                            width: 10,
                                            height: 10,
                                            decoration: BoxDecoration(
                                              color: isVeg
                                                  ? AppTheme.accent
                                                  : AppTheme.red,
                                              shape: BoxShape.circle,
                                              border: Border.all(
                                                  color: Colors.white,
                                                  width: 1.5),
                                            ),
                                          ),
                                        ),
                                        // Cart qty badge
                                        if (inCart)
                                          Positioned(
                                            top: 5,
                                            right: 5,
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 6,
                                                      vertical: 2),
                                              decoration: BoxDecoration(
                                                color: AppTheme.primary,
                                                borderRadius:
                                                    BorderRadius.circular(10),
                                              ),
                                              child: Text('${entry!.qty}',
                                                  style: const TextStyle(
                                                      color: Colors.white,
                                                      fontSize: 10,
                                                      fontWeight:
                                                          FontWeight.w800)),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  // Name + price
                                  Expanded(
                                    child: Padding(
                                      padding:
                                          const EdgeInsets.fromLTRB(8, 6, 8, 7),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(
                                            item['name'] ?? '',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 11,
                                              color: inCart
                                                  ? AppTheme.primary
                                                  : AppTheme.text1,
                                              height: 1.3,
                                            ),
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          Text(
                                            '₹${_fmt.format(displayPrice)}${hasVariants ? '+' : ''}',
                                            style: TextStyle(
                                              color: inCart
                                                  ? AppTheme.primary
                                                  : AppTheme.text2,
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ]),
    );
  }
}

// ── Item Detail Screen (full screen) ──────────────────────────────────────
class _ItemDetailScreen extends StatefulWidget {
  final Map<String, dynamic> item;
  final NumberFormat fmt;
  final CartEntry? existing;

  const _ItemDetailScreen(
      {required this.item, required this.fmt, this.existing});

  @override
  State<_ItemDetailScreen> createState() => _ItemDetailScreenState();
}

class _ItemDetailScreenState extends State<_ItemDetailScreen> {
  int? _selectedVariantId;
  double _variantPrice = 0;
  final Map<int, Set<int>> _selectedOptions =
      {}; // groupId -> selected optionIds
  int _qty = 1;

  List<Map<String, dynamic>> get _variants => List<Map<String, dynamic>>.from(
      (widget.item['variants'] as List? ?? []).whereType<Map>());

  List<Map<String, dynamic>> _addonGroupsFor(int? variantId) {
    if (variantId != null && _variants.isNotEmpty) {
      final v = _variants.firstWhere((v) => toIntOrNull(v['id']) == variantId,
          orElse: () => {});
      final vGroups = v['addon_groups'] as List? ?? [];
      if (vGroups.isNotEmpty)
        return List<Map<String, dynamic>>.from(vGroups.whereType<Map>());
    }
    return List<Map<String, dynamic>>.from(
        (widget.item['addon_groups'] as List? ?? []).whereType<Map>());
  }

  @override
  void initState() {
    super.initState();
    // Pre-select default variant
    if (_variants.isNotEmpty) {
      final def = _variants.firstWhere(
          (v) => v['is_default'] == 1 || v['is_default'] == true,
          orElse: () => _variants.first);
      _selectedVariantId = toIntOrNull(def['id']);
      _variantPrice = toDouble(def['price']);
    } else {
      _variantPrice =
          toDouble(widget.item['base_price'] ?? widget.item['price']);
    }
    // Restore existing selection
    if (widget.existing != null) {
      _qty = widget.existing!.qty;
    }
  }

  void _selectVariant(Map<String, dynamic> v) {
    setState(() {
      _selectedVariantId = toIntOrNull(v['id']);
      _variantPrice = toDouble(v['price']);
      _selectedOptions.clear(); // reset addons on variant change
    });
  }

  void _toggleOption(int groupId, int optionId, bool isRequired) {
    setState(() {
      _selectedOptions.putIfAbsent(groupId, () => {});
      if (isRequired) {
        // Radio behaviour for required groups
        _selectedOptions[groupId] = {optionId};
      } else {
        if (_selectedOptions[groupId]!.contains(optionId)) {
          _selectedOptions[groupId]!.remove(optionId);
        } else {
          _selectedOptions[groupId]!.add(optionId);
        }
      }
    });
  }

  double get _addonTotal {
    double total = 0;
    for (final group in _addonGroupsFor(_selectedVariantId)) {
      final groupId = toIntOrNull(group['id']) ?? 0;
      final opts = List<Map<String, dynamic>>.from(
          (group['options'] ?? group['addons'] ?? group['items'] ?? [])
              .whereType<Map>());
      final selected = _selectedOptions[groupId] ?? {};
      for (final opt in opts) {
        if (selected.contains(toIntOrNull(opt['id']))) {
          total += toDouble(opt['price'] ?? opt['extra_price']);
        }
      }
    }
    return total;
  }

  double get _itemTotal => (_variantPrice + _addonTotal) * _qty;

  bool get _canAdd {
    // Check all required groups have a selection
    for (final group in _addonGroupsFor(_selectedVariantId)) {
      final isRequired = group['is_required'] == 1 ||
          group['is_required'] == true ||
          toInt(group['min_select']) > 0;
      if (isRequired) {
        final groupId = toIntOrNull(group['id']) ?? 0;
        if ((_selectedOptions[groupId] ?? {}).isEmpty) return false;
      }
    }
    // Variant required if variants exist
    if (_variants.isNotEmpty && _selectedVariantId == null) return false;
    return true;
  }

  void _confirm() {
    final groups = _addonGroupsFor(_selectedVariantId);
    final addons = <Map<String, dynamic>>[];
    for (final group in groups) {
      final groupId = toIntOrNull(group['id']) ?? 0;
      final opts = List<Map<String, dynamic>>.from(
          (group['options'] ?? group['addons'] ?? group['items'] ?? [])
              .whereType<Map>());
      final selected = _selectedOptions[groupId] ?? {};
      for (final opt in opts) {
        if (selected.contains(toIntOrNull(opt['id']))) {
          addons.add({
            'id': opt['id'],
            'name': opt['name'] ?? '',
            'price': toDouble(opt['price'] ?? opt['extra_price']),
            'addon_group_id': group['id'],
            'addon_group_name': group['name'] ?? '',
          });
        }
      }
    }
    Navigator.pop(
        context,
        CartEntry(
          qty: _qty,
          variantId: _selectedVariantId,
          variantName: _selectedVariantId != null
              ? (_variants.firstWhere(
                      (v) => toIntOrNull(v['id']) == _selectedVariantId,
                      orElse: () => {})['name'] ??
                  '')
              : '',
          variantPrice: _variantPrice,
          addons: addons,
        ));
  }

  @override
  Widget build(BuildContext context) {
    final addonGroups = _addonGroupsFor(_selectedVariantId);
    final fmt = widget.fmt;
    final item = widget.item;
    final isVeg = (item['food_type'] ?? item['type']) != 'non_veg';

    return Scaffold(
      
      body: Column(children: [
        // ── Image header (covers status bar via Stack) ─────────────────
        Stack(children: [
          _MenuItemImage(imageUrl: item['image_url'] as String?, height: 220),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0.25),
                    Colors.black.withValues(alpha: 0.60),
                  ],
                ),
              ),
            ),
          ),
          // Back button (top-left)
          Positioned(
            top: MediaQuery.of(context).padding.top + 8,
            left: 12,
            child: Material(
              color: Colors.black.withValues(alpha: 0.35),
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () => Navigator.pop(context),
                child: const Padding(
                  padding: EdgeInsets.all(8),
                  child: Icon(Icons.arrow_back, color: Colors.white, size: 20),
                ),
              ),
            ),
          ),
          // Item name + veg dot at bottom of image
          Positioned(
            left: 16,
            right: 16,
            bottom: 16,
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Container(
                width: 12,
                height: 12,
                margin: const EdgeInsets.only(bottom: 3),
                decoration: BoxDecoration(
                  color: isVeg ? AppTheme.accent : AppTheme.red,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 1.5),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  item['name'] ?? '',
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                    shadows: [
                      Shadow(
                          color: Colors.black54,
                          blurRadius: 6,
                          offset: Offset(0, 2))
                    ],
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ]),
          ),
        ]),

        // ── Scrollable body ────────────────────────────────────────────
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              // ── Variants (Choose Size) ──────────────────────────────
              if (_variants.isNotEmpty) ...[
                Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _variants.first['group_name'] ??
                            'Choose Size / Variant',
                        style: const TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 14),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 3),
                        decoration: BoxDecoration(
                          color: AppTheme.red.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                              color: AppTheme.red.withValues(alpha: 0.3)),
                        ),
                        child: const Text('Required',
                            style: TextStyle(
                                color: AppTheme.red,
                                fontSize: 11,
                                fontWeight: FontWeight.w700)),
                      ),
                    ]),
                const SizedBox(height: 10),
                ..._variants.map((v) {
                  final isSelected = _selectedVariantId == toIntOrNull(v['id']);
                  return GestureDetector(
                    onTap: () => _selectVariant(v),
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? AppTheme.red.withValues(alpha: 0.04)
                            : Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isSelected ? AppTheme.red : AppTheme.border,
                          width: isSelected ? 2 : 1,
                        ),
                      ),
                      child: Row(children: [
                        Container(
                          width: 20,
                          height: 20,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                                color:
                                    isSelected ? AppTheme.red : AppTheme.border,
                                width: 2),
                            color:
                                isSelected ? AppTheme.red : Colors.transparent,
                          ),
                          child: isSelected
                              ? const Icon(Icons.circle,
                                  color: Colors.white, size: 10)
                              : null,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                            child: Text(v['name'] ?? '',
                                style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: isSelected
                                        ? AppTheme.text1
                                        : AppTheme.text2))),
                        Text('₹${fmt.format(toDouble(v['price']))}',
                            style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color:
                                    isSelected ? AppTheme.red : AppTheme.text2,
                                fontSize: 15)),
                      ]),
                    ),
                  );
                }),
                const SizedBox(height: 8),
              ],

              // ── Addon Groups ────────────────────────────────────────
              ...addonGroups.map((group) {
                final groupId = toIntOrNull(group['id']) ?? 0;
                final groupName = group['name'] ?? 'Add-ons';
                final isRequired = group['is_required'] == 1 ||
                    group['is_required'] == true ||
                    toInt(group['min_select']) > 0;
                final maxSelect =
                    toInt(group['max_select'] ?? group['max_selections'] ?? 99);
                final opts = List<Map<String, dynamic>>.from(
                    (group['options'] ??
                            group['addons'] ??
                            group['items'] ??
                            [])
                        .whereType<Map>());
                final selectedIds = _selectedOptions[groupId] ?? {};

                if (opts.isEmpty) return const SizedBox.shrink();

                return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Divider(height: 20),
                      Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(groupName,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w800, fontSize: 14)),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 3),
                              decoration: BoxDecoration(
                                color: isRequired
                                    ? AppTheme.red.withValues(alpha: 0.1)
                                    : AppTheme.text3.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                isRequired
                                    ? 'Required'
                                    : 'Optional${maxSelect < 99 ? ' · up to $maxSelect' : ''}',
                                style: TextStyle(
                                  color: isRequired
                                      ? AppTheme.red
                                      : AppTheme.text3,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ]),
                      const SizedBox(height: 10),
                      ...opts.map((opt) {
                        final optId = toIntOrNull(opt['id']) ?? 0;
                        final isSelected = selectedIds.contains(optId);
                        final price =
                            toDouble(opt['price'] ?? opt['extra_price']);

                        return GestureDetector(
                          onTap: () =>
                              _toggleOption(groupId, optId, isRequired),
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 12),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? AppTheme.primary.withValues(alpha: 0.04)
                                  : Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: isSelected
                                    ? AppTheme.primary
                                    : AppTheme.border,
                                width: isSelected ? 2 : 1,
                              ),
                            ),
                            child: Row(children: [
                              // Radio for required (single), Checkbox for optional (multi)
                              isRequired
                                  ? Container(
                                      width: 20,
                                      height: 20,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                            color: isSelected
                                                ? AppTheme.primary
                                                : AppTheme.border,
                                            width: 2),
                                        color: isSelected
                                            ? AppTheme.primary
                                            : Colors.transparent,
                                      ),
                                      child: isSelected
                                          ? const Icon(Icons.circle,
                                              color: Colors.white, size: 10)
                                          : null,
                                    )
                                  : Container(
                                      width: 20,
                                      height: 20,
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(5),
                                        border: Border.all(
                                            color: isSelected
                                                ? AppTheme.primary
                                                : AppTheme.border,
                                            width: 2),
                                        color: isSelected
                                            ? AppTheme.primary
                                            : Colors.transparent,
                                      ),
                                      child: isSelected
                                          ? const Icon(Icons.check,
                                              color: Colors.white, size: 13)
                                          : null,
                                    ),
                              const SizedBox(width: 12),
                              Expanded(
                                  child: Text(opt['name'] ?? '',
                                      style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          color: isSelected
                                              ? AppTheme.text1
                                              : AppTheme.text2))),
                              if (price > 0)
                                Text('+₹${fmt.format(price)}',
                                    style: const TextStyle(
                                        color: Color(0xFFF97316),
                                        fontWeight: FontWeight.w700,
                                        fontSize: 14)),
                            ]),
                          ),
                        );
                      }),
                    ]);
              }),

              SizedBox(height: 8),
            ]),
          ),
        ),
        // ── Footer: qty + total + add button ──────────────────────────
        SafeArea(
          top: false,
          child: Container(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: Theme.of(context).dividerColor)),
            ),
            child: Column(children: [
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Text('Total',
                    style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38), fontSize: 13)),
                Text('₹${fmt.format(_itemTotal)}',
                    style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 20,
                        color: Theme.of(context).colorScheme.onSurface)),
              ]),
              SizedBox(height: 12),
              Row(children: [
                Container(
                  decoration: BoxDecoration(
                    border: Border.all(color: Theme.of(context).dividerColor),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    _QtyBtn(
                        icon: Icons.remove,
                        color: AppTheme.red,
                        onTap: () {
                          if (_qty > 1) setState(() => _qty--);
                        }),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      child: Text('$_qty',
                          style: const TextStyle(
                              fontWeight: FontWeight.w800, fontSize: 16)),
                    ),
                    _QtyBtn(
                        icon: Icons.add,
                        color: AppTheme.accent,
                        onTap: () => setState(() => _qty++)),
                  ]),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: _canAdd ? _confirm : null,
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                      disabledBackgroundColor: AppTheme.border,
                    ),
                    child: Text(
                      _canAdd
                          ? 'Add to Cart  •  ₹${fmt.format(_itemTotal)}'
                          : 'Select required options',
                      style: const TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 14),
                    ),
                  ),
                ),
              ]),
            ]),
          ),
        ),
      ]),
    );
  }
}

class _QtyBtn extends StatelessWidget {
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  const _QtyBtn({required this.icon, required this.color, required this.onTap});
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
              color: color.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(8)),
          child: Icon(icon, size: 18, color: color),
        ),
      );
}

class _MenuItemImage extends StatelessWidget {
  final String? imageUrl;
  final double height;

  const _MenuItemImage({this.imageUrl, this.height = 90});

  @override
  Widget build(BuildContext context) {
    final url = imageUrl;
    final isValid = url != null && url.isNotEmpty;
    final placeholder = Container(
      height: height,
      width: double.infinity,
      color: Theme.of(context).scaffoldBackgroundColor,
      child: Icon(Icons.restaurant_menu_outlined,
          color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38), size: height * 0.38),
    );

    if (!isValid) return placeholder;

    final fullUrl = url.startsWith('http') ? url : 'https://restobay.com$url';

    return Image.network(
      fullUrl,
      height: height,
      width: double.infinity,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => placeholder,
      loadingBuilder: (_, child, progress) {
        if (progress == null) return child;
        return Container(
          height: height,
          width: double.infinity,
          color: Theme.of(context).scaffoldBackgroundColor,
          child: Center(
            child: SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppTheme.primary,
                value: progress.expectedTotalBytes != null
                    ? progress.cumulativeBytesLoaded /
                        progress.expectedTotalBytes!
                    : null,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _CatChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _CatChip(
      {required this.label, required this.selected, required this.onTap});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(right: 6),
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            decoration: BoxDecoration(
              color: selected ? AppTheme.primary : AppTheme.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                  color: selected ? AppTheme.primary : AppTheme.border),
            ),
            child: Text(label,
                style: TextStyle(
                  color: selected ? Colors.white : AppTheme.text2,
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                )),
          ),
        ),
      );
}
