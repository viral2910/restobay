import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../utils/theme.dart';
import '../../widgets/shared_widgets.dart';
import '../../services/api_service.dart';
import '../../utils/safe_convert.dart';

class MenuManagementScreen extends StatefulWidget {
  const MenuManagementScreen({super.key});
  @override
  State<MenuManagementScreen> createState() => _MenuManagementScreenState();
}

class _MenuManagementScreenState extends State<MenuManagementScreen>
    with SingleTickerProviderStateMixin {
  final _api = ApiService.instance;
  late TabController _tabs;
  List<Map<String, dynamic>> _items = [], _categories = [], _filtered = [];
  bool _loading = true;
  int? _catFilter;
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
    _load();
    _search.addListener(_filter);
  }

  @override
  void dispose() {
    _tabs.dispose();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final results =
          await Future.wait([_api.getMenuItems(), _api.getCategories()]);
      _items = List<Map<String, dynamic>>.from(asList(results[0]));
      _categories = List<Map<String, dynamic>>.from(asList(results[1]));
      _filter();
    } catch (e) {
      _showErr('$e');
    }
    setState(() => _loading = false);
  }

  void _filter() {
    var list = _items.toList();
    if (_catFilter != null)
      list = list.where((i) => i['category_id'] == _catFilter).toList();
    final q = _search.text.trim().toLowerCase();
    if (q.isNotEmpty)
      list = list
          .where((i) => (i['name'] as String? ?? '').toLowerCase().contains(q))
          .toList();
    setState(() => _filtered = list);
  }

  Future<void> _toggleAvailable(Map<String, dynamic> item) async {
    try {
      await _api.toggleMenuItemAvailability(
          item['id'] as int, item['is_available'] != 1);
      await _load();
    } catch (e) {
      _showErr('$e');
    }
  }

  Future<void> _deleteItem(Map<String, dynamic> item) async {
    if (await confirmDelete(context, item['name'])) {
      try {
        await _api.deleteMenuItem(item['id'] as int);
        await _load();
      } catch (e) {
        _showErr('$e');
      }
    }
  }

  Future<void> _deleteCategory(Map<String, dynamic> cat) async {
    if (await confirmDelete(context, cat['name'])) {
      try {
        await _api.deleteCategory(cat['id'] as int);
        await _load();
      } catch (e) {
        _showErr('$e');
      }
    }
  }

  void _showErr(String m) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(m), backgroundColor: AppTheme.red));

  void _openItemForm([Map<String, dynamic>? item]) => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => MenuItemFormScreen(
            item: item,
            categories: _categories,
            onSaved: _load,
          ),
        ),
      );

  void _openCategoryForm([Map<String, dynamic>? cat]) => showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _CategoryForm(cat: cat, onSaved: _load));

  @override
  Widget build(BuildContext context) {
    final fmt = NumberFormat('#,##0.00', 'en_IN');
    return Scaffold(
      
      appBar: AppBar(
        title: Text('Menu Management'),
        bottom: TabBar(
            controller: _tabs,
            tabs: const [Tab(text: 'Items'), Tab(text: 'Categories')],
            labelColor: AppTheme.primary,
            indicatorColor: AppTheme.primary),
        actions: [
          IconButton(icon:  Icon(Icons.refresh), onPressed: _load)
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () =>
            _tabs.index == 0 ? _openItemForm() : _openCategoryForm(),
        backgroundColor: AppTheme.primary,
        icon: const Icon(Icons.add, color: Colors.white),
        label: AnimatedBuilder(
            animation: _tabs,
            builder: (_, __) => Text(
                _tabs.index == 0 ? 'Add Item' : 'Add Category',
                style: const TextStyle(color: Colors.white))),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(controller: _tabs, children: [
              // Items tab
              Column(children: [
                Container(
                    color: Theme.of(context).colorScheme.surface,
                    padding: const EdgeInsets.all(12),
                    child: Column(children: [
                      AppSearchBar(
                          controller: _search,
                          hint: 'Search menu items…',
                          onClear: () {
                            _search.clear();
                            _filter();
                          }),
                      const SizedBox(height: 8),
                      SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(children: [
                            _CatChip(
                                label: 'All',
                                selected: _catFilter == null,
                                onTap: () {
                                  setState(() => _catFilter = null);
                                  _filter();
                                }),
                            ..._categories.map((c) => _CatChip(
                                label: c['name'] ?? '',
                                selected: _catFilter == c['id'],
                                onTap: () {
                                  setState(() => _catFilter = c['id'] as int?);
                                  _filter();
                                })),
                          ])),
                    ])),
                Expanded(
                  child: _filtered.isEmpty
                      ? const EmptyState(
                          message: 'No menu items found',
                          icon: Icons.restaurant_menu_outlined)
                      : ListView.separated(
                          padding: const EdgeInsets.all(12),
                          itemCount: _filtered.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 8),
                          itemBuilder: (_, i) {
                            final item = _filtered[i];
                            final isAvail = item['is_available'] == 1 ||
                                item['is_available'] == true;
                            final foodType =
                                item['food_type'] ?? item['type'] ?? 'veg';
                            final isVeg = foodType == 'veg';
                            final isEgg = foodType == 'egg';
                            final hasVariants =
                                (item['variants'] as List? ?? []).isNotEmpty;
                            final variantCount =
                                (item['variants'] as List? ?? []).length;
                            return Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                  color: Theme.of(context).colorScheme.surface,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: Theme.of(context).dividerColor)),
                              child: Row(children: [
                                Container(
                                    width: 10,
                                    height: 10,
                                    decoration: BoxDecoration(
                                        color: isVeg
                                            ? AppTheme.accent
                                            : isEgg
                                                ? const Color(0xFFEAB308)
                                                : AppTheme.red,
                                        shape: BoxShape.circle)),
                                SizedBox(width: 10),
                                Expanded(
                                    child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                      Row(children: [
                                        Text(item['name'] ?? '',
                                            style: TextStyle(
                                                fontWeight: FontWeight.w700,
                                                color: Theme.of(context).colorScheme.onSurface)),
                                        if (item['is_featured'] == 1 ||
                                            item['is_featured'] == true)
                                          Padding(
                                            padding: EdgeInsets.only(left: 4),
                                            child: Text('⭐',
                                                style: TextStyle(fontSize: 11)),
                                          ),
                                      ]),
                                      Text(
                                          '${item['category']?['name'] ?? 'Uncategorised'} · ₹${fmt.format(toDouble(item['base_price'] ?? item['price']))}${hasVariants ? ' · $variantCount variants' : ''}',
                                          style: TextStyle(
                                              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38),
                                              fontSize: 12)),
                                    ])),
                                Switch(
                                    value: isAvail,
                                    onChanged: (_) => _toggleAvailable(item),
                                    activeColor: AppTheme.accent,
                                    materialTapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap),
                                PopupMenuButton<String>(
                                  onSelected: (v) {
                                    if (v == 'edit') _openItemForm(item);
                                    if (v == 'delete') _deleteItem(item);
                                  },
                                  itemBuilder: (_) => const [
                                    PopupMenuItem(
                                        value: 'edit',
                                        child: ListTile(
                                            leading: Icon(Icons.edit_outlined),
                                            title: Text('Edit'),
                                            dense: true)),
                                    PopupMenuItem(
                                        value: 'delete',
                                        child: ListTile(
                                            leading: Icon(Icons.delete_outline,
                                                color: AppTheme.red),
                                            title: Text('Delete',
                                                style: TextStyle(
                                                    color: AppTheme.red)),
                                            dense: true)),
                                  ],
                                ),
                              ]),
                            );
                          }),
                ),
              ]),

              // Categories tab
              _categories.isEmpty
                  ? EmptyState(
                      message: 'No categories yet',
                      icon: Icons.category_outlined,
                      actionLabel: 'Add Category',
                      onAction: () => _openCategoryForm())
                  : ListView.separated(
                      padding: const EdgeInsets.all(12),
                      itemCount: _categories.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (_, i) {
                        final cat = _categories[i];
                        final count = _items
                            .where((item) => item['category_id'] == cat['id'])
                            .length;
                        return Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.surface,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Theme.of(context).dividerColor)),
                          child: Row(children: [
                            Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                    color: AppTheme.primary.withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(10)),
                                child: Icon(Icons.category,
                                    color: AppTheme.primary, size: 20)),
                             SizedBox(width: 12),
                            Expanded(
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                  Text(cat['name'] ?? '',
                                      style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          color: Theme.of(context).colorScheme.onSurface)),
                                  Text(
                                      '$count items · ${cat['description'] ?? ''}',
                                      style: TextStyle(
                                          color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38), fontSize: 12)),
                                ])),
                            IconButton(
                                icon: const Icon(Icons.edit_outlined, size: 18),
                                onPressed: () => _openCategoryForm(cat)),
                            IconButton(
                                icon: const Icon(Icons.delete_outline,
                                    size: 18, color: AppTheme.red),
                                onPressed: () => _deleteCategory(cat)),
                          ]),
                        );
                      }),
            ]),
    );
  }
}

// ── Variant model ─────────────────────────────────────────────────────────────
class _Variant {
  final TextEditingController name = TextEditingController();
  final TextEditingController price = TextEditingController();
  bool isDefault;
  Set<int> selectedAddonGroupIds;

  _Variant({
    String nameVal = '',
    String priceVal = '',
    this.isDefault = false,
    Set<int>? addonGroupIds,
  }) : selectedAddonGroupIds = addonGroupIds ?? {} {
    name.text = nameVal;
    price.text = priceVal;
  }

  void dispose() {
    name.dispose();
    price.dispose();
  }
}

// ── Full-screen Menu Item Form ────────────────────────────────────────────────
class MenuItemFormScreen extends StatefulWidget {
  final Map<String, dynamic>? item;
  final List<Map<String, dynamic>> categories;
  final VoidCallback onSaved;

  const MenuItemFormScreen({
    super.key,
    this.item,
    required this.categories,
    required this.onSaved,
  });

  @override
  State<MenuItemFormScreen> createState() => _MenuItemFormScreenState();
}

class _MenuItemFormScreenState extends State<MenuItemFormScreen> {
  final _api = ApiService.instance;
  final _form = GlobalKey<FormState>();

  // Basic fields
  final _name = TextEditingController();
  final _desc = TextEditingController();
  final _basePrice = TextEditingController();
  final _prepTime = TextEditingController();
  final _sortOrder = TextEditingController();

  int? _categoryId;
  String _foodType = 'veg';
  int _taxRatePct = 5;
  bool _isFeatured = false;
  bool _isAvailable = true;

  // Variants
  final List<_Variant> _variants = [];

  // Addon groups
  List<Map<String, dynamic>> _allAddonGroups = [];

  // Item-level addon groups (when no variants)
  Set<int> _itemAddonGroupIds = {};

  bool _loading = true;
  bool _saving = false;

  bool get _isEdit => widget.item != null;

  @override
  void initState() {
    super.initState();
    _loadAddonGroups();
  }

  Future<void> _loadAddonGroups() async {
    setState(() => _loading = true);
    try {
      final res = await _api.getAddonGroups();
      _allAddonGroups = List<Map<String, dynamic>>.from(asList(res));
    } catch (_) {}

    // Pre-fill if editing
    final item = widget.item;
    if (item != null) {
      _name.text = item['name'] ?? '';
      _desc.text = item['description'] ?? '';
      _basePrice.text = '${toDouble(item['base_price'] ?? item['price'])}';
      _prepTime.text = '${item['prep_time_min'] ?? item['prep_time'] ?? 10}';
      _sortOrder.text = '${item['sort_order'] ?? 0}';
      _categoryId = toIntOrNull(item['category_id']);
      _foodType = item['food_type'] ?? item['type'] ?? 'veg';
      _taxRatePct = toInt(item['tax_rate_pct'] ?? item['tax_rate'] ?? 5);
      if (![0, 5, 12, 18].contains(_taxRatePct)) _taxRatePct = 5;
      _isFeatured = item['is_featured'] == 1 || item['is_featured'] == true;
      _isAvailable = item['is_available'] != 0 && item['is_available'] != false;

      // Load existing variants
      final existingVariants = List<Map<String, dynamic>>.from(
          (item['variants'] as List? ?? []).whereType<Map>());

      // Find default index
      int defaultIdx = 0;
      for (int i = 0; i < existingVariants.length; i++) {
        final isDef = existingVariants[i]['is_default'];
        if (isDef == 1 || isDef == true) {
          defaultIdx = i;
          break;
        }
      }

      for (int i = 0; i < existingVariants.length; i++) {
        final v = existingVariants[i];
        final vGroups = List<Map<String, dynamic>>.from(
            (v['addon_groups'] ?? v['addonGroups'] ?? []).whereType<Map>());
        final groupIds = vGroups.map((g) => toInt(g['id'])).toSet();
        _variants.add(_Variant(
          nameVal: v['name'] ?? '',
          priceVal: '${toDouble(v['price'])}',
          isDefault: i == defaultIdx,
          addonGroupIds: groupIds,
        ));
      }

      // Item-level addon groups
      final itemGroups = List<Map<String, dynamic>>.from(
          (item['addon_groups'] ?? item['addonGroups'] ?? []).whereType<Map>());
      _itemAddonGroupIds = itemGroups.map((g) => toInt(g['id'])).toSet();
    } else {
      _prepTime.text = '10';
      _sortOrder.text = '0';
    }

    setState(() => _loading = false);
  }

  @override
  void dispose() {
    _name.dispose();
    _desc.dispose();
    _basePrice.dispose();
    _prepTime.dispose();
    _sortOrder.dispose();
    for (final v in _variants) v.dispose();
    super.dispose();
  }

  void _addVariant([String name = '']) {
    setState(() {
      final isFirst = _variants.isEmpty;
      _variants.add(_Variant(
        nameVal: name,
        isDefault: isFirst,
      ));
    });
  }

  void _removeVariant(int idx) {
    setState(() {
      final wasDefault = _variants[idx].isDefault;
      _variants[idx].dispose();
      _variants.removeAt(idx);
      if (wasDefault && _variants.isNotEmpty) {
        _variants[0].isDefault = true;
      }
    });
  }

  void _setDefault(int idx) {
    setState(() {
      for (int i = 0; i < _variants.length; i++) {
        _variants[i].isDefault = i == idx;
      }
    });
  }

  void _toggleVariantAddonGroup(int variantIdx, int groupId) {
    setState(() {
      final ids = _variants[variantIdx].selectedAddonGroupIds;
      if (ids.contains(groupId)) {
        ids.remove(groupId);
      } else {
        ids.add(groupId);
      }
    });
  }

  void _toggleItemAddonGroup(int groupId) {
    setState(() {
      if (_itemAddonGroupIds.contains(groupId)) {
        _itemAddonGroupIds.remove(groupId);
      } else {
        _itemAddonGroupIds.add(groupId);
      }
    });
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (_categoryId == null) {
      _showErr('Please select a category');
      return;
    }

    setState(() => _saving = true);

    final data = <String, dynamic>{
      'name': _name.text.trim(),
      'description': _desc.text.trim(),
      'category_id': _categoryId,
      'base_price': double.tryParse(_basePrice.text) ?? 0,
      'food_type': _foodType,
      'tax_rate_pct': _taxRatePct,
      'prep_time_min': int.tryParse(_prepTime.text) ?? 0,
      'sort_order': int.tryParse(_sortOrder.text) ?? 0,
      'is_featured': _isFeatured ? 1 : 0,
      'is_available': _isAvailable ? 1 : 0,
    };

    // Variants
    if (_variants.isNotEmpty) {
      data['variants'] = _variants
          .map((v) => {
                'name': v.name.text.trim(),
                'price': double.tryParse(v.price.text) ?? 0,
                'is_default': v.isDefault ? 1 : 0,
              })
          .toList();

      // Per-variant addon group IDs (parallel array)
      data['variants_addon_groups'] =
          _variants.map((v) => v.selectedAddonGroupIds.toList()).toList();
    } else {
      // Item-level addon groups
      if (_itemAddonGroupIds.isNotEmpty) {
        data['addon_group_ids'] = _itemAddonGroupIds.toList();
      }
    }

    try {
      if (_isEdit) {
        await _api.updateMenuItem(widget.item!['id'] as int, data);
      } else {
        await _api.createMenuItem(data);
      }
      widget.onSaved();
      if (mounted) Navigator.pop(context);
    } catch (e) {
      _showErr('$e');
    }

    setState(() => _saving = false);
  }

  void _showErr(String m) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(m), backgroundColor: AppTheme.red));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      
      appBar: AppBar(
        title: Text(
            _isEdit ? 'Edit: ${widget.item!['name'] ?? ''}' : 'Add Menu Item'),
        actions: [
          if (_saving)
            Padding(
              padding: EdgeInsets.all(16),
              child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2)),
            )
          else
            TextButton(
              onPressed: _save,
              child: Text(
                _isEdit ? 'Save' : 'Create',
                style:
                    const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
              ),
            ),
        ],
      ),
      body: _loading
          ?  Center(child: CircularProgressIndicator())
          : Form(
              key: _form,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  // ── Basic Info ──────────────────────────────────────────
                  _SectionHeader('Basic Info'),
                  const SizedBox(height: 12),

                  // Name
                  _FieldLabel('Item Name *'),
                  TextFormField(
                    controller: _name,
                    decoration: _inputDec('e.g. Paneer Tikka Masala'),
                    validator: (v) => v!.isEmpty ? 'Required' : null,
                  ),
                  const SizedBox(height: 14),

                  // Category + Food Type
                  Row(children: [
                    Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _FieldLabel('Category *'),
                            DropdownButtonFormField<int>(
                              value: _categoryId,
                              decoration: _inputDec('Select'),
                              items: widget.categories
                                  .map((c) => DropdownMenuItem<int>(
                                      value: toIntOrNull(c['id']),
                                      child: Text(c['name'] ?? '')))
                                  .toList(),
                              onChanged: (v) => setState(() => _categoryId = v),
                              validator: (v) => v == null ? 'Required' : null,
                            ),
                          ]),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _FieldLabel('Food Type *'),
                            DropdownButtonFormField<String>(
                              value: _foodType,
                              decoration: _inputDec(''),
                              items: const [
                                DropdownMenuItem(
                                    value: 'veg', child: Text('🟢 Veg')),
                                DropdownMenuItem(
                                    value: 'non_veg',
                                    child: Text('🔴 Non-Veg')),
                                DropdownMenuItem(
                                    value: 'egg', child: Text('🟡 Egg')),
                                DropdownMenuItem(
                                    value: 'vegan', child: Text('🌱 Vegan')),
                              ],
                              onChanged: (v) => setState(() => _foodType = v!),
                            ),
                          ]),
                    ),
                  ]),
                  const SizedBox(height: 14),

                  // Base Price + Tax Rate
                  Row(children: [
                    Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _FieldLabel('Base Price (₹) *'),
                            TextFormField(
                              controller: _basePrice,
                              keyboardType: TextInputType.number,
                              decoration: _inputDec('0.00'),
                              validator: (v) => v!.isEmpty ? 'Required' : null,
                            ),
                          ]),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _FieldLabel('Tax Rate (%)'),
                            DropdownButtonFormField<int>(
                              value: _taxRatePct,
                              decoration: _inputDec(''),
                              items: const [
                                DropdownMenuItem(
                                    value: 0, child: Text('0% GST')),
                                DropdownMenuItem(
                                    value: 5, child: Text('5% GST')),
                                DropdownMenuItem(
                                    value: 12, child: Text('12% GST')),
                                DropdownMenuItem(
                                    value: 18, child: Text('18% GST')),
                              ],
                              onChanged: (v) =>
                                  setState(() => _taxRatePct = v!),
                            ),
                          ]),
                    ),
                  ]),
                  const SizedBox(height: 14),

                  // Prep Time + Sort Order
                  Row(children: [
                    Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _FieldLabel('Prep Time (min)'),
                            TextFormField(
                              controller: _prepTime,
                              keyboardType: TextInputType.number,
                              decoration: _inputDec('10'),
                            ),
                          ]),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _FieldLabel('Sort Order'),
                            TextFormField(
                              controller: _sortOrder,
                              keyboardType: TextInputType.number,
                              decoration: _inputDec('0'),
                            ),
                          ]),
                    ),
                  ]),
                  const SizedBox(height: 14),

                  // Description
                  _FieldLabel('Description'),
                  TextFormField(
                    controller: _desc,
                    maxLines: 3,
                    decoration: _inputDec('Short description…'),
                  ),
                  const SizedBox(height: 14),

                  // Checkboxes
                  Row(children: [
                    Expanded(
                      child: _CheckRow(
                        label: 'Mark as Featured ⭐',
                        value: _isFeatured,
                        onChanged: (v) =>
                            setState(() => _isFeatured = v ?? false),
                      ),
                    ),
                    Expanded(
                      child: _CheckRow(
                        label: 'Currently Available',
                        value: _isAvailable,
                        onChanged: (v) =>
                            setState(() => _isAvailable = v ?? true),
                      ),
                    ),
                  ]),

                  // ── Variants & Addon Groups ─────────────────────────────
                  const SizedBox(height: 8),
                  _SectionHeader('Variants & Addon Groups'),
                  const SizedBox(height: 4),
                  Text(
                    '— each variant has its own addon groups. Leave empty to use item-level groups.',
                    style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38), fontSize: 11),
                  ),
                  const SizedBox(height: 12),

                  // Quick add variant presets
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(children: [
                      for (final preset in [
                        'Quarter',
                        'Half',
                        'Full',
                        'Regular',
                        'Medium',
                        'Large',
                        'Small',
                        'Single',
                        'Double'
                      ])
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: OutlinedButton(
                            onPressed: () => _addVariant(preset),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 6),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: Text(preset,
                                style: const TextStyle(fontSize: 12)),
                          ),
                        ),
                      OutlinedButton.icon(
                        onPressed: () => _addVariant(),
                        icon: const Icon(Icons.add, size: 14),
                        label: const Text('Custom',
                            style: TextStyle(fontSize: 12)),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 6),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                      ),
                    ]),
                  ),
                  const SizedBox(height: 12),

                  // Variant blocks
                  ..._variants.asMap().entries.map((entry) {
                    final idx = entry.key;
                    final v = entry.value;
                    return _VariantBlock(
                      index: idx,
                      variant: v,
                      allAddonGroups: _allAddonGroups,
                      onRemove: () => _removeVariant(idx),
                      onSetDefault: () => _setDefault(idx),
                      onToggleAddonGroup: (gid) =>
                          _toggleVariantAddonGroup(idx, gid),
                    );
                  }),

                  // Item-level addon groups (shown only when no variants)
                  if (_variants.isEmpty && _allAddonGroups.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    _FieldLabel('Addon Groups (item-level)'),
                    const SizedBox(height: 8),
                    _AddonGroupPicker(
                      allGroups: _allAddonGroups,
                      selectedIds: _itemAddonGroupIds,
                      onToggle: _toggleItemAddonGroup,
                    ),
                  ],

                  const SizedBox(height: 32),

                  // Save button
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _saving ? null : _save,
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      child: _saving
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                  color: Colors.white, strokeWidth: 2))
                          : Text(
                              _isEdit ? 'Save Changes' : 'Create Item',
                              style: const TextStyle(
                                  fontWeight: FontWeight.w800, fontSize: 15),
                            ),
                    ),
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
    );
  }

  InputDecoration _inputDec(String hint) => InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38), fontSize: 13),
        filled: true,
        fillColor: AppTheme.surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: Theme.of(context).dividerColor),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: Theme.of(context).dividerColor),
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      );
}

// ── Variant Block ─────────────────────────────────────────────────────────────
class _VariantBlock extends StatelessWidget {
  final int index;
  final _Variant variant;
  final List<Map<String, dynamic>> allAddonGroups;
  final VoidCallback onRemove;
  final VoidCallback onSetDefault;
  final ValueChanged<int> onToggleAddonGroup;

  const _VariantBlock({
    required this.index,
    required this.variant,
    required this.allAddonGroups,
    required this.onRemove,
    required this.onSetDefault,
    required this.onToggleAddonGroup,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: variant.isDefault ? AppTheme.accent : AppTheme.border,
          width: variant.isDefault ? 2 : 1,
        ),
        boxShadow: variant.isDefault
            ? [
                BoxShadow(
                    color: AppTheme.accent.withOpacity(0.15), blurRadius: 6)
              ]
            : null,
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          // Header
          Row(children: [
            Text(
              'Variant #${index + 1}',
              style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                  color: AppTheme.accent),
            ),
            if (variant.isDefault) ...[
              SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: AppTheme.accent,
                  borderRadius: BorderRadius.circular(20),
                ),
                child:  Text('✓ Default',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w700)),
              ),
            ],
            const Spacer(),
            if (!variant.isDefault)
              TextButton(
                onPressed: onSetDefault,
                style: TextButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  side: BorderSide(color: AppTheme.accent),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20)),
                ),
                child: Text('Set Default',
                    style: TextStyle(
                        color: AppTheme.accent,
                        fontSize: 11,
                        fontWeight: FontWeight.w600)),
              ),
            const SizedBox(width: 8),
            GestureDetector(
              onTap: onRemove,
              child: Icon(Icons.delete_outline,
                  size: 18, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38)),
            ),
          ]),
          SizedBox(height: 12),

          // Name + Price
          Row(children: [
            Expanded(
              flex: 2,
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _FieldLabel('Variant Name *'),
                    TextFormField(
                      controller: variant.name,
                      decoration: InputDecoration(
                        hintText: 'e.g. Half, Full…',
                        hintStyle: TextStyle(
                            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38), fontSize: 13),
                        filled: true,
                        fillColor: Theme.of(context).scaffoldBackgroundColor,
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: BorderSide(color: Theme.of(context).dividerColor)),
                        enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: BorderSide(color: Theme.of(context).dividerColor)),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 10),
                      ),
                      validator: (v) => v!.isEmpty ? 'Required' : null,
                    ),
                  ]),
            ),
            SizedBox(width: 10),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _FieldLabel('Price (₹) *'),
                    TextFormField(
                      controller: variant.price,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        hintText: '0.00',
                        hintStyle: TextStyle(
                            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38), fontSize: 13),
                        filled: true,
                        fillColor: Theme.of(context).scaffoldBackgroundColor,
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: BorderSide(color: Theme.of(context).dividerColor)),
                        enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: BorderSide(color: Theme.of(context).dividerColor)),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 10),
                      ),
                      validator: (v) => v!.isEmpty ? 'Required' : null,
                    ),
                  ]),
            ),
          ]),

          // Addon groups for this variant
          if (allAddonGroups.isNotEmpty) ...[
            const SizedBox(height: 12),
            _FieldLabel('Addon Groups for this variant'),
            const SizedBox(height: 6),
            _AddonGroupPicker(
              allGroups: allAddonGroups,
              selectedIds: variant.selectedAddonGroupIds,
              onToggle: onToggleAddonGroup,
            ),
          ],
        ]),
      ),
    );
  }
}

// ── Addon Group Picker ────────────────────────────────────────────────────────
class _AddonGroupPicker extends StatelessWidget {
  final List<Map<String, dynamic>> allGroups;
  final Set<int> selectedIds;
  final ValueChanged<int> onToggle;

  const _AddonGroupPicker({
    required this.allGroups,
    required this.selectedIds,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    if (allGroups.isEmpty) {
      return Text(
        'No addon groups yet. Create them first.',
        style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38), fontSize: 12),
      );
    }
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Theme.of(context).dividerColor),
      ),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: allGroups.map((g) {
          final gid = toInt(g['id']);
          final selected = selectedIds.contains(gid);
          final isRequired =
              (g['min_select'] ?? 0) > 0 || g['is_required'] == true;
          return GestureDetector(
            onTap: () => onToggle(gid),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: selected
                    ? AppTheme.accent.withOpacity(0.1)
                    : AppTheme.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: selected ? AppTheme.accent : AppTheme.border,
                  width: selected ? 1.5 : 1,
                ),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(
                  selected ? '☑' : '☐',
                  style: TextStyle(
                      color: selected ? AppTheme.accent : AppTheme.text3,
                      fontSize: 12),
                ),
                const SizedBox(width: 5),
                Text(
                  '${g['name'] ?? ''}${isRequired ? ' (req)' : ''}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                    color: selected ? AppTheme.accent : AppTheme.text2,
                  ),
                ),
              ]),
            ),
          );
        }).toList(),
      ),
    );
  }
}

// ── Category Form ─────────────────────────────────────────────────────────────
class _CategoryForm extends StatefulWidget {
  final Map<String, dynamic>? cat;
  final VoidCallback onSaved;
  const _CategoryForm({this.cat, required this.onSaved});
  @override
  State<_CategoryForm> createState() => _CategoryFormState();
}

class _CategoryFormState extends State<_CategoryForm> {
  final _api = ApiService.instance;
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController(), _desc = TextEditingController();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    if (widget.cat != null) {
      _name.text = widget.cat!['name'] ?? '';
      _desc.text = widget.cat!['description'] ?? '';
    }
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    final data = {'name': _name.text.trim(), 'description': _desc.text.trim()};
    try {
      if (widget.cat != null)
        await _api.updateCategory(widget.cat!['id'] as int, data);
      else
        await _api.createCategory(data);
      widget.onSaved();
      if (mounted) Navigator.pop(context);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$e'), backgroundColor: AppTheme.red));
    }
    setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding:
            EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Form(
                key: _form,
                child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                                widget.cat == null
                                    ? 'Add Category'
                                    : 'Edit Category',
                                style: const TextStyle(
                                    fontSize: 18, fontWeight: FontWeight.w800)),
                            IconButton(
                                icon: const Icon(Icons.close),
                                onPressed: () => Navigator.pop(context))
                          ]),
                      const SizedBox(height: 16),
                      FormFieldWrapper(
                          label: 'Name',
                          required: true,
                          child: TextFormField(
                              controller: _name,
                              decoration: const InputDecoration(
                                  hintText: 'e.g. Starters'),
                              validator: (v) =>
                                  v!.isEmpty ? 'Required' : null)),
                      FormFieldWrapper(
                          label: 'Description',
                          child: TextFormField(controller: _desc)),
                      SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                              onPressed: _saving ? null : _save,
                              child: Text(widget.cat == null
                                  ? 'Add Category'
                                  : 'Save'))),
                    ]))),
      );
}

// ── Small helpers ─────────────────────────────────────────────────────────────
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
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                  color: selected ? AppTheme.primary : AppTheme.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                      color: selected ? AppTheme.primary : AppTheme.border)),
              child: Text(label,
                  style: TextStyle(
                      color: selected ? Colors.white : AppTheme.text2,
                      fontSize: 12,
                      fontWeight:
                          selected ? FontWeight.w700 : FontWeight.w500)))));
}

class _SectionHeader extends StatelessWidget {
  final String text;
  const _SectionHeader(this.text);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 8, bottom: 4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(text,
              style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                  color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38),
                  letterSpacing: 0.5)),
          const Divider(height: 12),
        ]),
      );
}

class _FieldLabel extends StatelessWidget {
  final String text;
  const _FieldLabel(this.text);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 5),
        child: Text(text,
            style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 12,
                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6))),
      );
}

class _CheckRow extends StatelessWidget {
  final String label;
  final bool value;
  final ValueChanged<bool?> onChanged;
  const _CheckRow(
      {required this.label, required this.value, required this.onChanged});
  @override
  Widget build(BuildContext context) => Row(children: [
        Checkbox(
            value: value,
            onChanged: onChanged,
            activeColor: AppTheme.accent,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap),
        Flexible(
            child: Text(label,
                style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurface))),
      ]);
}
