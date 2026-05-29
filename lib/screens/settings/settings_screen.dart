import 'dart:convert';
import 'package:flutter/material.dart';
import '../../utils/theme.dart';
import '../../widgets/shared_widgets.dart';
import '../../services/api_service.dart';
import '../../utils/safe_convert.dart';
import '../../services/printer_service.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen>
    with SingleTickerProviderStateMixin {
  final _api = ApiService.instance;
  late TabController _tabs;

  int? _restaurantId;
  Map<String, dynamic> _settings = {};
  bool _loadingProfile = true;

  List<Map<String, dynamic>> _discounts = [];
  bool _loadingDiscounts = true;

  List<Map<String, dynamic>> _printers = [];
  bool _loadingPrinters = true;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 3, vsync: this);
    _tabs.addListener(() => setState(() {}));
    _loadAll();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    await Future.wait([_loadProfile(), _loadDiscounts(), _loadPrinters()]);
  }

  Future<void> _loadProfile() async {
    setState(() => _loadingProfile = true);
    try {
      final me = await _api.me();
      final rid = toIntOrNull(me['data']?['restaurant']?['id'] ??
          me['data']?['user']?['restaurant_id']);
      if (rid != null) {
        _restaurantId = rid;
        final res = await _api.getRestaurantSettings(rid);
        final d = res['data'] ?? res;
        if (d is Map<String, dynamic>) setState(() => _settings = d);
      }
    } catch (e) {
      _showErr('Failed to load settings: $e');
    }
    setState(() => _loadingProfile = false);
  }

  Future<void> _loadDiscounts() async {
    setState(() => _loadingDiscounts = true);
    try {
      final res = await _api.getDiscounts();
      _discounts = List<Map<String, dynamic>>.from(asList(res));
    } catch (e) {
      _showErr('$e');
    }
    setState(() => _loadingDiscounts = false);
  }

  Future<void> _loadPrinters() async {
    setState(() => _loadingPrinters = true);
    try {
      final res = await _api.getPrinters();
      _printers = List<Map<String, dynamic>>.from(asList(res));
    } catch (e) {
      _showErr('$e');
    }
    setState(() => _loadingPrinters = false);
  }

  void _showErr(String m) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(m), backgroundColor: AppTheme.red));
  void _showOk(String m) => ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(m), backgroundColor: AppTheme.accent));

  Future<void> _deleteDiscount(Map<String, dynamic> d) async {
    if (await confirmDelete(context, d['name'])) {
      try {
        await _api.deleteDiscount(toInt(d['id']));
        await _loadDiscounts();
        _showOk('Discount deleted');
      } catch (e) {
        _showErr('$e');
      }
    }
  }

  void _openDiscountForm([Map<String, dynamic>? d]) => showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (_) => _DiscountForm(
          discount: d,
          onSaved: () async {
            await _loadDiscounts();
            _showOk(d == null ? 'Discount created' : 'Discount updated');
          },
        ),
      );

  Future<void> _deletePrinter(Map<String, dynamic> p) async {
    if (await confirmDelete(context, p['name'])) {
      try {
        await _api.deletePrinter(toInt(p['id']));
        await _loadPrinters();
        _showOk('Printer deleted');
      } catch (e) {
        _showErr('$e');
      }
    }
  }

  void _openPrinterForm([Map<String, dynamic>? p]) => showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (_) => _PrinterForm(
          printer: p,
          onSaved: () async {
            await _loadPrinters();
            _showOk(p == null ? 'Printer added' : 'Printer updated');
          },
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      
      appBar: AppBar(
        title: const Text('Settings'),
        bottom: TabBar(
          controller: _tabs,
          labelColor: AppTheme.primary,
          indicatorColor: AppTheme.primary,
          tabs: const [
            Tab(text: 'Restaurant'),
            Tab(text: 'Discounts'),
            Tab(text: 'Printers'),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              if (_tabs.index == 0) _loadProfile();
              if (_tabs.index == 1) _loadDiscounts();
              if (_tabs.index == 2) _loadPrinters();
            },
          ),
        ],
      ),
      floatingActionButton: _tabs.index == 1
          ? FloatingActionButton.extended(
              onPressed: () => _openDiscountForm(),
              backgroundColor: AppTheme.primary,
              icon: const Icon(Icons.add, color: Colors.white),
              label: const Text('Add Discount',
                  style: TextStyle(color: Colors.white)),
            )
          : _tabs.index == 2
              ? FloatingActionButton.extended(
                  onPressed: () => _openPrinterForm(),
                  backgroundColor: AppTheme.primary,
                  icon: const Icon(Icons.add, color: Colors.white),
                  label: const Text('Add Printer',
                      style: TextStyle(color: Colors.white)),
                )
              : null,
      body: TabBarView(
        controller: _tabs,
        children: [
          _buildProfile(),
          _buildDiscounts(),
          _buildPrinters(),
        ],
      ),
    );
  }

  Widget _buildProfile() {
    if (_loadingProfile)
      return const Center(child: CircularProgressIndicator());
    return _RestaurantSettingsForm(
      settings: _settings,
      restaurantId: _restaurantId,
      onSaved: () async {
        await _loadProfile();
        _showOk('Settings saved');
      },
    );
  }

  Widget _buildDiscounts() {
    if (_loadingDiscounts)
      return const Center(child: CircularProgressIndicator());
    final active = _discounts
        .where((d) => d['is_active'] == 1 || d['is_active'] == true)
        .toList();
    if (active.isEmpty) {
      return EmptyState(
        message: 'No discounts yet',
        icon: Icons.local_offer_outlined,
        actionLabel: 'Add Discount',
        onAction: () => _openDiscountForm(),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 100),
      itemCount: active.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (_, i) {
        final d = active[i];
        final type = d['type']?.toString() ?? 'percent';
        final value = toDouble(d['value']);
        final validTo = d['valid_to']?.toString() ?? '';
        final expired = validTo.isNotEmpty &&
            DateTime.tryParse(validTo)?.isBefore(DateTime.now()) == true;
        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
                color:
                    expired ? AppTheme.red.withOpacity(0.3) : AppTheme.border),
          ),
          child: Row(children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: AppTheme.purple.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppTheme.purple.withOpacity(0.3)),
              ),
              child: Text(
                type == 'percent'
                    ? '${value.toInt()}%'
                    : type == 'fixed'
                        ? '₹${value.toInt()}'
                        : 'BOGO',
                style: const TextStyle(
                    color: AppTheme.purple,
                    fontWeight: FontWeight.w800,
                    fontSize: 13),
              ),
            ),
            SizedBox(width: 12),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(d['name'] ?? '',
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    Text(
                      'Min ₹${toDouble(d['min_order_amt']).toInt()}'
                      '${validTo.isNotEmpty ? ' · Till $validTo' : ''}',
                      style:
                          TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38), fontSize: 11),
                    ),
                  ]),
            ),
            if (expired)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                    color: AppTheme.red.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(4)),
                child: const Text('EXPIRED',
                    style: TextStyle(
                        color: AppTheme.red,
                        fontSize: 9,
                        fontWeight: FontWeight.w800)),
              ),
            PopupMenuButton<String>(
              onSelected: (v) {
                if (v == 'edit') _openDiscountForm(d);
                if (v == 'del') _deleteDiscount(d);
              },
              itemBuilder: (_) => const [
                PopupMenuItem(
                    value: 'edit',
                    child: ListTile(
                        leading: Icon(Icons.edit_outlined),
                        title: Text('Edit'),
                        dense: true)),
                PopupMenuItem(
                    value: 'del',
                    child: ListTile(
                        leading:
                            Icon(Icons.delete_outline, color: AppTheme.red),
                        title: Text('Delete',
                            style: TextStyle(color: AppTheme.red)),
                        dense: true)),
              ],
            ),
          ]),
        );
      },
    );
  }

  Widget _buildPrinters() {
    if (_loadingPrinters)
      return const Center(child: CircularProgressIndicator());
    if (_printers.isEmpty) {
      return EmptyState(
        message: 'No printers configured',
        icon: Icons.print_outlined,
        actionLabel: 'Add Printer',
        onAction: () => _openPrinterForm(),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 100),
      itemCount: _printers.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (_, i) {
        final p = _printers[i];
        final isDefault = p['is_default'] == 1 || p['is_default'] == true;
        final useBill = p['use_for_bill'] == 1 || p['use_for_bill'] == true;
        final useKot = p['use_for_kot'] == 1 || p['use_for_kot'] == true;
        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
                color: isDefault ? AppTheme.primary : AppTheme.border,
                width: isDefault ? 2 : 1),
          ),
          child: Row(children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: isDefault
                    ? AppTheme.primary.withOpacity(0.1)
                    : AppTheme.background,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(Icons.print,
                  color: isDefault ? AppTheme.primary : AppTheme.text3,
                  size: 22),
            ),
            SizedBox(width: 12),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Text(p['name'] ?? '',
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                      if (isDefault) ...[
                         SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                              color: AppTheme.primary.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(4)),
                          child: const Text('DEFAULT',
                              style: TextStyle(
                                  color: AppTheme.primary,
                                  fontSize: 9,
                                  fontWeight: FontWeight.w800)),
                        ),
                      ],
                    ]),
                    Text(
                      '${(p['type'] ?? '').toString().toUpperCase()}'
                      '${(p['address'] ?? '').toString().isNotEmpty ? ' · ${p['address']}' : ''}'
                      ' · ${p['paper_width'] ?? 80}mm'
                      '${useBill ? ' · Bill' : ''}${useKot ? ' · KOT' : ''}',
                      style:
                          TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38), fontSize: 11),
                    ),
                  ]),
            ),
            PopupMenuButton<String>(
              onSelected: (v) {
                if (v == 'edit') _openPrinterForm(p);
                if (v == 'del') _deletePrinter(p);
              },
              itemBuilder: (_) => const [
                PopupMenuItem(
                    value: 'edit',
                    child: ListTile(
                        leading: Icon(Icons.edit_outlined),
                        title: Text('Edit'),
                        dense: true)),
                PopupMenuItem(
                    value: 'del',
                    child: ListTile(
                        leading:
                            Icon(Icons.delete_outline, color: AppTheme.red),
                        title: Text('Delete',
                            style: TextStyle(color: AppTheme.red)),
                        dense: true)),
              ],
            ),
          ]),
        );
      },
    );
  }
}

// ── Restaurant Settings Form ──────────────────────────────────────────────────

class _RestaurantSettingsForm extends StatefulWidget {
  final Map<String, dynamic> settings;
  final int? restaurantId;
  final VoidCallback onSaved;
  const _RestaurantSettingsForm(
      {required this.settings,
      required this.restaurantId,
      required this.onSaved});
  @override
  State<_RestaurantSettingsForm> createState() =>
      _RestaurantSettingsFormState();
}

class _RestaurantSettingsFormState extends State<_RestaurantSettingsForm> {
  final _api = ApiService.instance;

  // Branding
  final _restName = TextEditingController();
  final _slogan = TextEditingController();
  final _sloganHL = TextEditingController();
  final _subHeading = TextEditingController();
  final _logoUrl = TextEditingController();

  // Address
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _address = TextEditingController();
  final _city = TextEditingController();
  final _stateCtrl = TextEditingController();
  final _pincode = TextEditingController();
  final _gstin = TextEditingController();

  // GST
  final _cgst = TextEditingController();
  final _sgst = TextEditingController();
  final _igst = TextEditingController();
  final _svcCharge = TextEditingController();

  // Loyalty
  final _earnRatio = TextEditingController();
  final _redeemRatio = TextEditingController();
  final _minRedeem = TextEditingController();
  final _milestone = TextEditingController();

  // Delivery
  final _radiusKm = TextEditingController();
  final _lat = TextEditingController();
  final _lng = TextEditingController();

  // Theme colors
  final _primaryColor = TextEditingController();
  final _secondaryColor = TextEditingController();
  final _successColor = TextEditingController();
  final _infoColor = TextEditingController();
  final _couponColor = TextEditingController();

  // Banner URLs
  List<String> _bannerUrls = [];
  final _bannerUrlCtrl = TextEditingController();

  String _currency = 'INR';
  bool _taxInclusive = false;
  bool _allowCoupons = true;
  bool _allowLoyalty = true;
  bool _couponBlocks = true;
  bool _enforceRadius = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _fill();
  }

  void _fill() {
    final s = widget.settings;
    _restName.text = s['restaurant_name'] ?? s['name'] ?? '';
    _slogan.text = s['slogan'] ?? '';
    _sloganHL.text = s['slogan_highlight'] ?? '';
    _subHeading.text = s['sub_heading'] ?? '';
    _logoUrl.text = s['logo_url'] ?? '';
    _phone.text = s['phone'] ?? '';
    _email.text = s['email'] ?? '';
    _address.text = s['address'] ?? '';
    _city.text = s['city'] ?? '';
    _stateCtrl.text = s['state'] ?? '';
    _pincode.text = s['pincode'] ?? '';
    _gstin.text = s['gstin'] ?? '';
    _currency = s['currency']?.toString() ?? 'INR';
    if (!['INR', 'USD', 'EUR'].contains(_currency)) _currency = 'INR';
    _cgst.text = '${toDouble(s['cgst_pct'])}';
    _sgst.text = '${toDouble(s['sgst_pct'])}';
    _igst.text = '${toDouble(s['igst_pct'])}';
    _svcCharge.text = '${toDouble(s['service_charge_pct'])}';
    _taxInclusive = s['tax_inclusive'] == true || s['tax_inclusive'] == 1;
    _earnRatio.text = '${s['points_earn_ratio'] ?? 1}';
    _redeemRatio.text = '${s['points_redeem_ratio'] ?? 0.25}';
    _minRedeem.text = '${s['points_min_redeem'] ?? 100}';
    _milestone.text = '${s['points_milestone'] ?? 500}';
    _allowCoupons = s['allow_coupons'] != false && s['allow_coupons'] != 0;
    _allowLoyalty = s['allow_loyalty'] != false && s['allow_loyalty'] != 0;
    _couponBlocks =
        s['coupon_blocks_loyalty'] != false && s['coupon_blocks_loyalty'] != 0;
    _radiusKm.text = '${s['delivery_radius_km'] ?? 5}';
    _lat.text = s['restaurant_latitude']?.toString() ?? '';
    _lng.text = s['restaurant_longitude']?.toString() ?? '';
    _enforceRadius = s['enforce_delivery_radius'] != false &&
        s['enforce_delivery_radius'] != 0;
    _primaryColor.text = s['primary_color'] ?? '#e23744';
    _secondaryColor.text = s['secondary_color'] ?? '#ff6b35';
    _successColor.text = s['success_color'] ?? '#26a65b';
    _infoColor.text = s['info_color'] ?? '#1a73e8';
    _couponColor.text = s['coupon_color'] ?? '#7c3aed';

    // Parse banner_images JSON
    final raw = s['banner_images'];
    if (raw is List) {
      _bannerUrls = List<String>.from(raw);
    } else if (raw is String && raw.isNotEmpty) {
      try {
        _bannerUrls = List<String>.from(jsonDecode(raw));
      } catch (_) {
        _bannerUrls = [];
      }
    }
  }

  @override
  void dispose() {
    for (final c in [
      _restName,
      _slogan,
      _sloganHL,
      _subHeading,
      _logoUrl,
      _phone,
      _email,
      _address,
      _city,
      _stateCtrl,
      _pincode,
      _gstin,
      _cgst,
      _sgst,
      _igst,
      _svcCharge,
      _earnRatio,
      _redeemRatio,
      _minRedeem,
      _milestone,
      _radiusKm,
      _lat,
      _lng,
      _primaryColor,
      _secondaryColor,
      _successColor,
      _infoColor,
      _couponColor,
      _bannerUrlCtrl,
    ]) c.dispose();
    super.dispose();
  }

  void _addBanner() {
    final url = _bannerUrlCtrl.text.trim();
    if (url.isEmpty || !url.startsWith('http')) return;
    setState(() {
      _bannerUrls.add(url);
      _bannerUrlCtrl.clear();
    });
  }

  void _removeBanner(int idx) {
    setState(() => _bannerUrls.removeAt(idx));
  }

  Future<void> _save() async {
    if (widget.restaurantId == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Restaurant ID not found'),
          backgroundColor: AppTheme.red));
      return;
    }
    setState(() => _saving = true);
    final data = <String, dynamic>{
      'restaurant_id': widget.restaurantId,
      'restaurant_name': _restName.text.trim(),
      'slogan': _slogan.text.trim(),
      'slogan_highlight': _sloganHL.text.trim(),
      'sub_heading': _subHeading.text.trim(),
      if (_logoUrl.text.trim().isNotEmpty) 'logo_url': _logoUrl.text.trim(),
      'phone': _phone.text.trim(),
      'email': _email.text.trim(),
      'address': _address.text.trim(),
      'city': _city.text.trim(),
      'state': _stateCtrl.text.trim(),
      'pincode': _pincode.text.trim(),
      'gstin': _gstin.text.trim(),
      'currency': _currency,
      'cgst_pct': double.tryParse(_cgst.text) ?? 0,
      'sgst_pct': double.tryParse(_sgst.text) ?? 0,
      'igst_pct': double.tryParse(_igst.text) ?? 0,
      'service_charge_pct': double.tryParse(_svcCharge.text) ?? 0,
      'tax_inclusive': _taxInclusive ? 1 : 0,
      'points_earn_ratio': double.tryParse(_earnRatio.text) ?? 1,
      'points_redeem_ratio': double.tryParse(_redeemRatio.text) ?? 0.25,
      'points_min_redeem': int.tryParse(_minRedeem.text) ?? 100,
      'points_milestone': int.tryParse(_milestone.text) ?? 500,
      'allow_coupons': _allowCoupons ? 1 : 0,
      'allow_loyalty': _allowLoyalty ? 1 : 0,
      'coupon_blocks_loyalty': _couponBlocks ? 1 : 0,
      'delivery_radius_km': double.tryParse(_radiusKm.text) ?? 5,
      if (_lat.text.trim().isNotEmpty)
        'restaurant_latitude': double.tryParse(_lat.text),
      if (_lng.text.trim().isNotEmpty)
        'restaurant_longitude': double.tryParse(_lng.text),
      'enforce_delivery_radius': _enforceRadius ? 1 : 0,
      'primary_color': _primaryColor.text.trim(),
      'secondary_color': _secondaryColor.text.trim(),
      'success_color': _successColor.text.trim(),
      'info_color': _infoColor.text.trim(),
      'coupon_color': _couponColor.text.trim(),
      'banner_images': jsonEncode(_bannerUrls),
    };
    try {
      await _api.updateRestaurantSettings(widget.restaurantId!, data);
      widget.onSaved();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$e'), backgroundColor: AppTheme.red));
    }
    setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // ── Branding ───────────────────────────────────────────────────────
        _Card(context, '🏷️', 'Branding', 'Name, slogan shown on customer storefront', [
            _F(context, 'Restaurant Name', _restName,
              hint: 'e.g. The Grand Spice Kitchen'),
            _F(context, 'Slogan', _slogan, hint: 'Fresh, Flavourful Every Order'),
            _F(context, 'Slogan Highlight Word', _sloganHL,
              hint: 'Flavourful',
              helper: 'This word will be highlighted with accent colour'),
            _F(context, 'Sub-heading', _subHeading,
              hint: 'Handcrafted dishes made with the finest spices'),
            _F(context, 'Logo URL', _logoUrl,
              hint: 'https://...', helper: 'Direct image URL for your logo'),
        ]),
        SizedBox(height: 14),

        // ── Banner Images ──────────────────────────────────────────────────
        _Card(context,
            '🖼️', 'Banner Images', 'Slideshow shown on customer storefront', [
          if (_bannerUrls.isNotEmpty) ...[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _bannerUrls.asMap().entries.map((e) {
                return Stack(children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.network(
                      e.value,
                      width: 100,
                      height: 60,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(
                        width: 100,
                        height: 60,
                        color: Theme.of(context).scaffoldBackgroundColor,
                        child:  Icon(Icons.broken_image,
                            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38), size: 20),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 2,
                    right: 2,
                    child: GestureDetector(
                      onTap: () => _removeBanner(e.key),
                      child: Container(
                        width: 20,
                        height: 20,
                        decoration: BoxDecoration(
                            color: AppTheme.red, shape: BoxShape.circle),
                        child: const Icon(Icons.close,
                            color: Colors.white, size: 12),
                      ),
                    ),
                  ),
                ]);
              }).toList(),
            ),
            SizedBox(height: 12),
          ],
          Row(children: [
            Expanded(
              child: TextField(
                controller: _bannerUrlCtrl,
                decoration: InputDecoration(
                  hintText: 'https://... (banner image URL)',
                  hintStyle:
                      TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38), fontSize: 12),
                  filled: true,
                  fillColor: Theme.of(context).scaffoldBackgroundColor,
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide(color: Theme.of(context).dividerColor)),
                  enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide(color: Theme.of(context).dividerColor)),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                ),
              ),
            ),
            SizedBox(width: 8),
            ElevatedButton(
              onPressed: _addBanner,
              style: ElevatedButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12)),
              child:  Text('Add'),
            ),
          ]),
          const SizedBox(height: 4),
          Text('JPG, PNG or WebP · Recommended: 1200×500px',
              style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38), fontSize: 11)),
        ]),
        const SizedBox(height: 14),

        // ── Address ────────────────────────────────────────────────────────
        _Card(context, '📍', 'Restaurant Address', 'Shown on receipts and storefront', [
          Row(children: [
            Expanded(child:   _F(context, 'Phone', _phone, hint: '+91 98765 43210')),
            const SizedBox(width: 12),
            Expanded(
                child:   _F(context, 'Email', _email,
                    hint: 'restaurant@example.com',
                    keyboardType: TextInputType.emailAddress)),
          ]),
            _F(context, 'Address', _address, hint: 'Shop No. / Building / Street'),
          Row(children: [
            Expanded(child:   _F(context, 'City', _city, hint: 'Mumbai')),
            const SizedBox(width: 12),
            Expanded(child:   _F(context, 'State', _stateCtrl, hint: 'Maharashtra')),
          ]),
          Row(children: [
            Expanded(child:   _F(context, 'Pincode', _pincode, hint: '400001')),
            const SizedBox(width: 12),
            Expanded(child:   _F(context, 'GSTIN', _gstin, hint: '27AABCT1332L1ZV')),
          ]),
          _DDField<String>(context,
            label: 'Currency',
            value: _currency,
            items: const [
              DropdownMenuItem(value: 'INR', child: Text('₹ INR')),
              DropdownMenuItem(value: 'USD', child: Text(r'$ USD')),
              DropdownMenuItem(value: 'EUR', child: Text('€ EUR')),
            ],
            onChanged: (v) => setState(() => _currency = v!),
          ),
        ]),
        const SizedBox(height: 14),

        // ── GST ────────────────────────────────────────────────────────────
        _Card(context, '🧾', 'GST Details', 'Tax rates applied to orders and receipts', [
          Row(children: [
            Expanded(
                child:   _F(context, 'CGST %', _cgst,
                    hint: '2.5', keyboardType: TextInputType.number)),
            const SizedBox(width: 12),
            Expanded(
                child:   _F(context, 'SGST %', _sgst,
                    hint: '2.5', keyboardType: TextInputType.number)),
            const SizedBox(width: 12),
            Expanded(
                child:   _F(context, 'IGST %', _igst,
                    hint: '0',
                    keyboardType: TextInputType.number,
                    helper: 'Inter-state only')),
          ]),
            _F(context, 'Service Charge %', _svcCharge,
              hint: '0', keyboardType: TextInputType.number),
            _Toggle(context, 'Tax Inclusive Pricing', 'Prices shown as tax-inclusive',
              _taxInclusive, (v) => setState(() => _taxInclusive = v)),
        ]),
        const SizedBox(height: 14),

        // ── Loyalty ────────────────────────────────────────────────────────
        _Card(context, '⭐', 'Loyalty & Points',
            'Configure how customers earn and redeem points', [
          Row(children: [
            Expanded(
                child:   _F(context, 'Earn Ratio', _earnRatio,
                    hint: '1',
                    keyboardType: TextInputType.number,
                    helper: 'Points per ₹ spent')),
            const SizedBox(width: 12),
            Expanded(
                child:   _F(context, 'Redeem Ratio', _redeemRatio,
                    hint: '0.25',
                    keyboardType: TextInputType.number,
                    helper: '₹ value per point')),
          ]),
          Row(children: [
            Expanded(
                child:   _F(context, 'Min Points to Redeem', _minRedeem,
                    hint: '100', keyboardType: TextInputType.number)),
            const SizedBox(width: 12),
            Expanded(
                child:   _F(context, 'Points Milestone', _milestone,
                    hint: '500',
                    keyboardType: TextInputType.number,
                    helper: 'Earn milestone reward')),
          ]),
        ]),
        const SizedBox(height: 14),

        // ── Feature Flags ──────────────────────────────────────────────────
        _Card(context,
            '🎛️', 'Feature Flags', 'Toggle features on customer storefront', [
            _Flag(context, 'Allow Coupons', 'Customers can apply coupon codes at checkout',
              _allowCoupons, (v) => setState(() => _allowCoupons = v)),
          const SizedBox(height: 8),
            _Flag(context,
              'Allow Loyalty Points',
              'Customers earn and redeem loyalty points on orders',
              _allowLoyalty,
              (v) => setState(() => _allowLoyalty = v)),
          const SizedBox(height: 8),
            _Flag(context,
              'Coupon Blocks Loyalty Redemption',
              'When coupon applied, loyalty points cannot also be redeemed',
              _couponBlocks,
              (v) => setState(() => _couponBlocks = v)),
        ]),
        const SizedBox(height: 14),

        // ── Delivery Radius ────────────────────────────────────────────────
        _Card(context, '🛵', 'Delivery Radius',
            'Orders accepted only within this radius', [
            _Flag(context,
              'Enforce Delivery Radius',
              'Reject orders placed from outside the radius',
              _enforceRadius,
              (v) => setState(() => _enforceRadius = v)),
          const SizedBox(height: 12),
            _F(context, 'Radius (km)', _radiusKm,
              hint: '5', keyboardType: TextInputType.number),
          Row(children: [
            Expanded(
                child:   _F(context, 'Latitude', _lat,
                    hint: '19.0760',
                    keyboardType: const TextInputType.numberWithOptions(
                        decimal: true, signed: true))),
            const SizedBox(width: 12),
            Expanded(
                child:   _F(context, 'Longitude', _lng,
                    hint: '72.8777',
                    keyboardType: const TextInputType.numberWithOptions(
                        decimal: true, signed: true))),
          ]),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppTheme.primary.withOpacity(0.06),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppTheme.primary.withOpacity(0.2)),
            ),
            child: Row(children: [
              const Icon(Icons.info_outline, color: AppTheme.primary, size: 14),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'To pick location on map, use the web admin panel.',
                  style: TextStyle(color: AppTheme.primary, fontSize: 11),
                ),
              ),
            ]),
          ),
        ]),
        const SizedBox(height: 14),

        // ── Theme Colors ───────────────────────────────────────────────────
        _Card(context, '🎨', 'Theme Colors', 'Brand colors on customer storefront', [
          _ColorField('Primary Color', _primaryColor,
              helper: 'Main brand color — header, buttons, prices'),
          _ColorField('Secondary Color', _secondaryColor,
              helper: 'Accent highlights & hover states'),
          _ColorField('Success Color', _successColor,
              helper: 'Veg dots, success messages'),
          _ColorField('Info Color', _infoColor, helper: 'Info badges & links'),
          _ColorField('Coupon Color', _couponColor,
              helper: 'Coupons & offer styling'),
          TextButton.icon(
            onPressed: () {
              setState(() {
                _primaryColor.text = '#e23744';
                _secondaryColor.text = '#ff6b35';
                _successColor.text = '#26a65b';
                _infoColor.text = '#1a73e8';
                _couponColor.text = '#7c3aed';
              });
            },
            icon: const Icon(Icons.refresh, size: 16),
            label: const Text('Reset to defaults'),
          ),
        ]),
        const SizedBox(height: 24),

        // Save
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: _saving ? null : _save,
            icon: _saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                        color: Colors.white, strokeWidth: 2))
                : const Icon(Icons.save_outlined),
            label: const Text('Save Settings',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ),
        const SizedBox(height: 40),
      ],
    );
  }
}

// ── Helpers ───────────────────────────────────────────────────────────────────

Widget _Card(BuildContext context,
        String emoji, String title, String subtitle, List<Widget> children) =>
    Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Theme.of(context).dividerColor),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
          child: Row(children: [
            Text(emoji, style: const TextStyle(fontSize: 20)),
            SizedBox(width: 10),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text(title,
                      style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                          color: Theme.of(context).colorScheme.onSurface)),
                  Text(subtitle,
                      style:
                          TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38), fontSize: 11)),
                ])),
          ]),
        ),
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.start, children: children),
        ),
      ]),
    );

Widget _F(BuildContext context,
  String label,
  TextEditingController ctrl, {
  String hint = '',
  String? helper,
  TextInputType keyboardType = TextInputType.text,
}) =>
    Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label,
            style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 12,
                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6))),
        SizedBox(height: 5),
        TextField(
          controller: ctrl,
          keyboardType: keyboardType,
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38), fontSize: 13),
            filled: true,
            fillColor: Theme.of(context).scaffoldBackgroundColor,
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: Theme.of(context).dividerColor)),
            enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: Theme.of(context).dividerColor)),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          ),
        ),
        if (helper != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(helper,
                style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38), fontSize: 11)),
          ),
      ]),
    );

class _ColorField extends StatefulWidget {
  final String label;
  final TextEditingController ctrl;
  final String? helper;
  const _ColorField(this.label, this.ctrl, {this.helper});
  @override
  State<_ColorField> createState() => _ColorFieldState();
}

class _ColorFieldState extends State<_ColorField> {
  @override
  void initState() {
    super.initState();
    widget.ctrl.addListener(_rebuild);
  }

  void _rebuild() => setState(() {});

  @override
  void dispose() {
    widget.ctrl.removeListener(_rebuild);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Color? previewColor;
    try {
      final hex = widget.ctrl.text.trim().replaceAll('#', '');
      if (hex.length == 6) {
        previewColor = Color(int.parse('FF$hex', radix: 16));
      }
    } catch (_) {}

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(widget.label,
            style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 12,
                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6))),
        SizedBox(height: 5),
        Row(children: [
          Container(
            width: 44,
            height: 44,
            margin: const EdgeInsets.only(right: 10),
            decoration: BoxDecoration(
              color: previewColor ?? AppTheme.border,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Theme.of(context).dividerColor),
            ),
          ),
          Expanded(
            child: TextField(
              controller: widget.ctrl,
              decoration: InputDecoration(
                hintText: '#000000',
                hintStyle: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38), fontSize: 13),
                filled: true,
                fillColor: Theme.of(context).scaffoldBackgroundColor,
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: Theme.of(context).dividerColor)),
                enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: Theme.of(context).dividerColor)),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              ),
            ),
          ),
        ]),
        if (widget.helper != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(widget.helper!,
                style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38), fontSize: 11)),
          ),
      ]),
    );
  }
}

Widget _DDField<T>(BuildContext context, {
  required String label,
  required T value,
  required List<DropdownMenuItem<T>> items,
  required ValueChanged<T?> onChanged,
}) =>
    Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label,
            style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 12,
                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6))),
        SizedBox(height: 5),
        DropdownButtonFormField<T>(
          value: value,
          items: items,
          onChanged: onChanged,
          decoration: InputDecoration(
            filled: true,
            fillColor: Theme.of(context).scaffoldBackgroundColor,
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: Theme.of(context).dividerColor)),
            enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: Theme.of(context).dividerColor)),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          ),
        ),
      ]),
    );

Widget _Toggle(BuildContext context,
        String label, String subtitle, bool value, ValueChanged<bool> fn) =>
    Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(children: [
        Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label,
              style: TextStyle(
                  fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurface)),
          Text(subtitle,
              style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38), fontSize: 12)),
        ])),
        Switch(value: value, onChanged: fn, activeColor: AppTheme.primary),
      ]),
    );

Widget _Flag(BuildContext context,
        String label, String subtitle, bool value, ValueChanged<bool> fn) =>
    GestureDetector(
      onTap: () => fn(!value),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color:
              value ? AppTheme.primary.withOpacity(0.04) : AppTheme.background,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
              color:
                  value ? AppTheme.primary.withOpacity(0.3) : AppTheme.border),
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Checkbox(
            value: value,
            onChanged: (v) => fn(v ?? false),
            activeColor: AppTheme.accent,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          SizedBox(width: 8),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(label,
                    style: const TextStyle(
                        fontWeight: FontWeight.w600, fontSize: 13)),
                Text(subtitle,
                    style:
                        TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38), fontSize: 12)),
              ])),
        ]),
      ),
    );

// ── Discount Form ─────────────────────────────────────────────────────────────

class _DiscountForm extends StatefulWidget {
  final Map<String, dynamic>? discount;
  final VoidCallback onSaved;
  const _DiscountForm({this.discount, required this.onSaved});
  @override
  State<_DiscountForm> createState() => _DiscountFormState();
}

class _DiscountFormState extends State<_DiscountForm> {
  final _api = ApiService.instance;
  final _name = TextEditingController();
  final _value = TextEditingController();
  final _minOrder = TextEditingController();
  final _maxDiscount = TextEditingController();
  final _validFrom = TextEditingController();
  final _validTo = TextEditingController();
  String _type = 'percent';
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final d = widget.discount;
    if (d != null) {
      _name.text = d['name'] ?? '';
      _type = d['type']?.toString() ?? 'percent';
      _value.text = '${toDouble(d['value'])}';
      _minOrder.text = '${toDouble(d['min_order_amt'])}';
      _maxDiscount.text =
          d['max_discount'] != null ? '${toDouble(d['max_discount'])}' : '';
      _validFrom.text = d['valid_from']?.toString().substring(0, 10) ?? '';
      _validTo.text = d['valid_to']?.toString().substring(0, 10) ?? '';
    }
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) return;
    setState(() => _saving = true);
    final data = <String, dynamic>{
      'name': _name.text.trim(),
      'type': _type,
      'value': double.tryParse(_value.text) ?? 0,
      'min_order_amt': double.tryParse(_minOrder.text) ?? 0,
      if (_maxDiscount.text.isNotEmpty)
        'max_discount': double.tryParse(_maxDiscount.text),
      if (_validFrom.text.isNotEmpty) 'valid_from': _validFrom.text,
      if (_validTo.text.isNotEmpty) 'valid_to': _validTo.text,
    };
    try {
      if (widget.discount != null)
        await _api.updateDiscount(toInt(widget.discount!['id']), data);
      else
        await _api.createDiscount(data);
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
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                          widget.discount == null
                              ? 'Add Discount'
                              : 'Edit Discount',
                          style: const TextStyle(
                              fontSize: 18, fontWeight: FontWeight.w800)),
                      IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.pop(context)),
                    ]),
                const SizedBox(height: 16),
                FormFieldWrapper(
                    label: 'Name',
                    required: true,
                    child: TextField(
                        controller: _name,
                        decoration: const InputDecoration(
                            hintText: 'e.g. Happy Hour'))),
                FormFieldWrapper(
                    label: 'Type',
                    child: Row(children: [
                      Expanded(
                          child:   _TBtn(context, '% Percent', 'percent', _type,
                              (v) => setState(() => _type = v))),
                      const SizedBox(width: 8),
                      Expanded(
                          child:   _TBtn(context, '₹ Fixed', 'fixed', _type,
                              (v) => setState(() => _type = v))),
                      const SizedBox(width: 8),
                      Expanded(
                          child:   _TBtn(context, 'BOGO', 'bogo', _type,
                              (v) => setState(() => _type = v))),
                    ])),
                Row(children: [
                  Expanded(
                      child: FormFieldWrapper(
                          label: 'Value',
                          required: true,
                          child: TextField(
                              controller: _value,
                              keyboardType: TextInputType.number,
                              decoration:
                                  const InputDecoration(hintText: '0')))),
                  const SizedBox(width: 12),
                  Expanded(
                      child: FormFieldWrapper(
                          label: 'Min Order ₹',
                          child: TextField(
                              controller: _minOrder,
                              keyboardType: TextInputType.number,
                              decoration:
                                  const InputDecoration(hintText: '0')))),
                ]),
                FormFieldWrapper(
                    label: 'Max Discount ₹ (optional)',
                    child: TextField(
                        controller: _maxDiscount,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                            hintText: 'Leave empty for no limit'))),
                Row(children: [
                  Expanded(
                      child: FormFieldWrapper(
                          label: 'Valid From',
                          child: TextField(
                              controller: _validFrom,
                              decoration: const InputDecoration(
                                  hintText: '2026-01-01')))),
                  const SizedBox(width: 12),
                  Expanded(
                      child: FormFieldWrapper(
                          label: 'Valid To',
                          child: TextField(
                              controller: _validTo,
                              decoration: const InputDecoration(
                                  hintText: '2026-12-31')))),
                ]),
                const SizedBox(height: 8),
                SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _saving ? null : _save,
                      child: _saving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                  color: Colors.white, strokeWidth: 2))
                          : Text(widget.discount == null
                              ? 'Create Discount'
                              : 'Save Changes'),
                    )),
              ]),
        ),
      );
}

// ── Printer Form ──────────────────────────────────────────────────────────────

class _PrinterForm extends StatefulWidget {
  final Map<String, dynamic>? printer;
  final VoidCallback onSaved;
  const _PrinterForm({this.printer, required this.onSaved});
  @override
  State<_PrinterForm> createState() => _PrinterFormState();
}

class _PrinterFormState extends State<_PrinterForm> {
  final _api = ApiService.instance;
  final _name = TextEditingController();
  final _address = TextEditingController();
  String _type = 'bluetooth';
  int _paperWidth = 80;
  bool _useBill = true, _useKot = false, _isDefault = false, _saving = false;
  List<BluetoothInfo> _btDevices = [];
  bool _scanning = false;

  @override
  void initState() {
    super.initState();
    final p = widget.printer;
    if (p != null) {
      _name.text = p['name'] ?? '';
      _address.text = p['address'] ?? '';
      _type = p['type']?.toString() ?? 'bluetooth';
      _paperWidth = toInt(p['paper_width'] ?? 80);
      if (![58, 80].contains(_paperWidth)) _paperWidth = 80;
      _useBill = p['use_for_bill'] == 1 || p['use_for_bill'] == true;
      _useKot = p['use_for_kot'] == 1 || p['use_for_kot'] == true;
      _isDefault = p['is_default'] == 1 || p['is_default'] == true;
    }
  }

  Future<void> _scanBluetooth() async {
    setState(() { _scanning = true; _btDevices = []; });
    try {
      final devices = await PrinterService.instance.scanDevices();
      setState(() => _btDevices = devices);
    } catch (_) {}
    setState(() => _scanning = false);
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) return;
    setState(() => _saving = true);
    final data = <String, dynamic>{
      'name': _name.text.trim(),
      'type': _type,
      'address': _address.text.trim(),
      'paper_width': _paperWidth,
      'use_for_bill': _useBill ? 1 : 0,
      'use_for_kot': _useKot ? 1 : 0,
      'is_default': _isDefault ? 1 : 0,
    };
    try {
      if (widget.printer != null)
        await _api.updatePrinter(toInt(widget.printer!['id']), data);
      else
        await _api.createPrinter(data);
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
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                          widget.printer == null
                              ? 'Add Printer'
                              : 'Edit Printer',
                          style: const TextStyle(
                              fontSize: 18, fontWeight: FontWeight.w800)),
                      IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.pop(context)),
                    ]),
                const SizedBox(height: 16),
                FormFieldWrapper(
                    label: 'Printer Name',
                    required: true,
                    child: TextField(
                        controller: _name,
                        decoration: const InputDecoration(
                            hintText: 'e.g. Kitchen Printer'))),
                FormFieldWrapper(
                    label: 'Connection Type',
                    child: DropdownButtonFormField<String>(
                      value: _type,
                      items: const [
                        DropdownMenuItem(
                            value: 'bluetooth', child: Text('Bluetooth')),
                        DropdownMenuItem(value: 'wifi', child: Text('Wi-Fi')),
                        DropdownMenuItem(value: 'usb', child: Text('USB')),
                        DropdownMenuItem(
                            value: 'network', child: Text('Network')),
                      ],
                      onChanged: (v) => setState(() => _type = v!),
                    )),
                FormFieldWrapper(
                    label: 'Address / IP / MAC',
                    child: Row(children: [
                      Expanded(
                        child: TextField(
                            controller: _address,
                            decoration: const InputDecoration(
                                hintText: '192.168.1.100 or MAC address'))),
                      const SizedBox(width: 8),
                      if (_type == 'bluetooth')
                        ElevatedButton.icon(
                          onPressed: _scanning ? null : _scanBluetooth,
                          icon: _scanning
                              ? const SizedBox(width: 14, height: 14,
                                  child: CircularProgressIndicator(strokeWidth: 2))
                              : const Icon(Icons.bluetooth_searching, size: 18),
                          label: const Text('Scan'),
                        ),
                    ])),
                if (_type == 'bluetooth' && _btDevices.isNotEmpty)
                  FormFieldWrapper(
                      label: 'Paired Devices',
                      child: Column(
                        children: _btDevices.map((d) => ListTile(
                          dense: true,
                          title: Text(d.name),
                          subtitle: Text(d.macAdress),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => setState(() => _address.text = d.macAdress),
                        )).toList(),
                      )),
                FormFieldWrapper(
                    label: 'Paper Width',
                    child: Row(children: [
                      Expanded(
                          child:   _TBtn(context, '58mm', '58', '$_paperWidth',
                              (_) => setState(() => _paperWidth = 58))),
                      const SizedBox(width: 8),
                      Expanded(
                          child:   _TBtn(context, '80mm', '80', '$_paperWidth',
                              (_) => setState(() => _paperWidth = 80))),
                    ])),
                Row(children: [
                  Expanded(
                      child:   _ChkTile(context, 'Use for Bills', _useBill,
                          (v) => setState(() => _useBill = v ?? true))),
                  Expanded(
                      child:   _ChkTile(context, 'Use for KOT', _useKot,
                          (v) => setState(() => _useKot = v ?? false))),
                ]),
                  _ChkTile(context, 'Set as Default Printer', _isDefault,
                    (v) => setState(() => _isDefault = v ?? false)),
                const SizedBox(height: 16),
                SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _saving ? null : _save,
                      child: _saving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                  color: Colors.white, strokeWidth: 2))
                          : Text(widget.printer == null
                              ? 'Add Printer'
                              : 'Save Changes'),
                    )),
              ]),
        ),
      );
}

// ── Tiny helpers ──────────────────────────────────────────────────────────────

Widget _TBtn(BuildContext context,
    String label, String value, String selected, ValueChanged<String> fn) {
  final sel = value == selected;
  return GestureDetector(
    onTap: () => fn(value),
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        color: sel ? AppTheme.primary.withOpacity(0.1) : AppTheme.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
            color: sel ? AppTheme.primary : AppTheme.border,
            width: sel ? 2 : 1),
      ),
      child: Text(label,
          textAlign: TextAlign.center,
          style: TextStyle(
              fontWeight: sel ? FontWeight.w700 : FontWeight.w400,
              color: sel ? AppTheme.primary : AppTheme.text2,
              fontSize: 12)),
    ),
  );
}

Widget _ChkTile(BuildContext context,String label, bool value, ValueChanged<bool?> onChanged) =>
    Row(children: [
      Checkbox(
          value: value,
          onChanged: onChanged,
          activeColor: AppTheme.primary,
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap),
      Flexible(
          child: Text(label,
              style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurface))),
    ]);
