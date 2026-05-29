import 'dart:convert';
import 'package:http/http.dart' as http;
import 'storage_service.dart';

class ApiService {
  static final ApiService instance = ApiService._();
  ApiService._();

  static const String baseUrl = 'https://admin.restobay.com';
  static const String apiBase = '$baseUrl/api';

  String? _token;
  int? _restaurantId;
  Map<String, dynamic>? currentUser;

  Future<String?> get token async {
    _token ??= StorageService.getString('auth_token');
    return _token;
  }

  Future<int?> get restaurantId async {
    _restaurantId ??=
        int.tryParse(StorageService.getString('restaurant_id') ?? '');
    return _restaurantId;
  }

  Future<void> _save(String key, String val) async {
    await StorageService.setString(key, val);
  }

  Future<void> clearSession() async {
    _token = null;
    _restaurantId = null;
    currentUser = null;
    await StorageService.remove('auth_token');
    await StorageService.remove('restaurant_id');
    await StorageService.remove('user_name');
    await StorageService.remove('user_role');
    await StorageService.remove('user_modules');
  }

  Future<Map<String, String>> _headers() async {
    final t = await token;
    return {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (t != null) 'Authorization': 'Bearer $t',
    };
  }

  // ── Core HTTP ─────────────────────────────────────────────────────────────

  Future<dynamic> get(String path, {Map<String, String>? query}) async {
    var uri = Uri.parse('$apiBase$path');
    if (query != null && query.isNotEmpty)
      uri = uri.replace(queryParameters: query);
    final res = await http
        .get(uri, headers: await _headers())
        .timeout(const Duration(seconds: 15));
    return _parse(res);
  }

  Future<dynamic> post(String path, Map<String, dynamic> body) async {
    final res = await http
        .post(Uri.parse('$apiBase$path'),
            headers: await _headers(), body: jsonEncode(body))
        .timeout(const Duration(seconds: 15));
    return _parse(res);
  }

  Future<dynamic> put(String path, Map<String, dynamic> body) async {
    final res = await http
        .put(Uri.parse('$apiBase$path'),
            headers: await _headers(), body: jsonEncode(body))
        .timeout(const Duration(seconds: 15));
    return _parse(res);
  }

  Future<dynamic> patch(String path, [Map<String, dynamic>? body]) async {
    final res = await http
        .patch(Uri.parse('$apiBase$path'),
            headers: await _headers(),
            body: body != null ? jsonEncode(body) : null)
        .timeout(const Duration(seconds: 15));
    return _parse(res);
  }

  Future<dynamic> delete(String path) async {
    final res = await http
        .delete(Uri.parse('$apiBase$path'), headers: await _headers())
        .timeout(const Duration(seconds: 15));
    return _parse(res);
  }

  dynamic _parse(http.Response res) {
    dynamic body;
    try {
      body = jsonDecode(res.body);
    } catch (_) {
      body = {'message': res.body};
    }
    if (res.statusCode >= 200 && res.statusCode < 300) return body;
    final msg = body is Map
        ? (body['message'] ?? body['error'] ?? 'Error ${res.statusCode}')
        : 'Error ${res.statusCode}';
    throw ApiException(msg.toString(), res.statusCode);
  }

  // ── Session persistence ───────────────────────────────────────────────────

  Future<void> _saveUser(Map<String, dynamic> user) async {
    await _save('user_name', user['name'] ?? '');
    await _save('user_role', user['role'] ?? '');
    await _save('user_modules', jsonEncode(user['allowed_modules'] ?? []));
  }

  Future<void> restoreSession() async {
    _token = StorageService.getString('auth_token');
    if (_token == null) return;
    final name = StorageService.getString('user_name');
    final role = StorageService.getString('user_role');
    final modules = StorageService.getString('user_modules');
    if (name != null && role != null) {
      currentUser = {
        'name': name,
        'role': role,
        'allowed_modules': modules != null ? jsonDecode(modules) : [],
      };
    }
    final rId = StorageService.getString('restaurant_id');
    if (rId != null) _restaurantId = int.tryParse(rId);
  }

  Future<void> updateToken(String token) async {
    _token = token;
    await _save('auth_token', token);
  }

  // ── AUTH ──────────────────────────────────────────────────────────────────

  Future<Map<String, dynamic>> login(String email, String password) async {
    final res = await http
        .post(
          Uri.parse('$apiBase/auth/login'),
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json'
          },
          body: jsonEncode({'email': email, 'password': password}),
        )
        .timeout(const Duration(seconds: 15));
    final body = _parse(res) as Map<String, dynamic>;

    // token
    final t = body['token'] ?? body['data']?['token'] ?? body['access_token'];
    if (t != null) {
      _token = t.toString();
      await _save('auth_token', _token!);
    }

    // restaurant id
    final rId = body['data']?['restaurant']?['id'] ?? body['restaurant_id'];
    if (rId != null) {
      _restaurantId = rId as int;
      await _save('restaurant_id', '$rId');
    }

    // fetch full user
    try {
      final meRes = await http.get(
        Uri.parse('$apiBase/auth/me'),
        headers: {
          'Accept': 'application/json',
          'Authorization': 'Bearer $_token',
        },
      ).timeout(const Duration(seconds: 10));
      final meBody = _parse(meRes) as Map<String, dynamic>;
      final user = meBody['data']?['user'] ?? {};
      currentUser = {
        'name': user['name'],
        'role': user['role'],
        'allowed_modules': user['allowed_modules'] ?? [],
      };
    } catch (_) {
      final user = body['data']?['user'] ?? {};
      currentUser = {
        'name': user['name'],
        'role': user['role'],
        'allowed_modules': [],
      };
    }

    // persist user to storage
    if (currentUser != null) await _saveUser(currentUser!);

    return body;
  }

  Future<void> logout() async {
    try {
      await post('/auth/logout', {});
    } catch (_) {}
    await clearSession();
  }

  Future<dynamic> me() async => get('/auth/me');

  // ── DASHBOARD ─────────────────────────────────────────────────────────────

  Future<Map<String, dynamic>> getDashboard({String? date}) async {
    final d = date ?? DateTime.now().toIso8601String().substring(0, 10);
    final results = await Future.wait([
      get('/orders', query: {'date': d, 'per_page': '50'}),
      get('/tables'),
      get('/kots', query: {'status': 'pending'}),
      get('/reports/sales', query: {'date_from': d, 'date_to': d}),
      get('/reports/items',
          query: {'date_from': d, 'date_to': d, 'limit': '5'}),
    ]);
    final orders = asList(results[0]);
    final tables = asList(results[1]);
    final kots = asList(results[2]);
    final sales = asMap(results[3]);
    final topItems = asList(results[4]);
    final totals = (sales['data'] as Map?)?['totals'] as Map? ?? {};
    final occupied = tables.where((t) => t['status'] == 'occupied').length;
    final completed = orders
        .where((o) => ['completed', 'ready'].contains(o['status']))
        .length;
    final cancelled = orders.where((o) => o['status'] == 'cancelled').length;
    return {
      'stats': {
        'total_revenue': totals['total_sales'] ?? 0,
        'avg_order_value': totals['avg_order_value'] ?? 0,
        'total_orders': orders.length,
        'completed_orders': completed,
        'cancelled_orders': cancelled,
        'total_tables': tables.length,
        'occupied_tables': occupied,
        'kots_pending': kots.length,
      },
      'recent_orders': orders.take(8).toList(),
      'top_items': topItems
          .map((i) => {
                'name': i['name'] ?? '',
                'qty': i['total_qty'] ?? 0,
                'revenue': i['total_revenue'] ?? 0,
              })
          .toList(),
    };
  }

  // ── MENU ──────────────────────────────────────────────────────────────────

  Future<dynamic> getMenuItems({int? categoryId, String? search}) async =>
      get('/menu/items', query: {
        if (categoryId != null) 'category_id': '$categoryId',
        if (search != null && search.isNotEmpty) 'search': search,
      });
  Future<dynamic> getMenuItem(int id) async => get('/menu/items/$id');
  Future<dynamic> createMenuItem(Map<String, dynamic> data) async =>
      post('/menu/items', data);
  Future<dynamic> updateMenuItem(int id, Map<String, dynamic> data) async =>
      put('/menu/items/$id', data);
  Future<dynamic> deleteMenuItem(int id) async => delete('/menu/items/$id');
  Future<dynamic> toggleMenuItemAvailability(int id, bool _) async =>
      patch('/menu/items/$id/toggle');
  Future<dynamic> getCategories() async => get('/menu/categories');
  Future<dynamic> createCategory(Map<String, dynamic> data) async =>
      post('/menu/categories', data);
  Future<dynamic> updateCategory(int id, Map<String, dynamic> data) async =>
      put('/menu/categories/$id', data);
  Future<dynamic> deleteCategory(int id) async =>
      delete('/menu/categories/$id');
  Future<dynamic> getAddonGroups() async => get('/addon-groups');
  Future<dynamic> createAddonGroup(Map<String, dynamic> data) async =>
      post('/menu/addon-groups', data);
  Future<dynamic> updateAddonGroup(int id, Map<String, dynamic> data) async =>
      put('/menu/addon-groups/$id', data);
  Future<dynamic> deleteAddonGroup(int id) async =>
      delete('/menu/addon-groups/$id');

  // ── ORDERS ────────────────────────────────────────────────────────────────

  Future<dynamic> getOrders(
          {String? status, String? search, int? tableId}) async =>
      get('/orders', query: {
        if (status != null) 'status': status,
        if (search != null && search.isNotEmpty) 'search': search,
        if (tableId != null) 'table_id': '$tableId',
        'per_page': '50',
      });
  Future<dynamic> getOrder(int id) async => get('/orders/$id');
  Future<dynamic> createOrder(Map<String, dynamic> data) async =>
      post('/orders', data);
  Future<dynamic> updateOrderStatus(int id, String status) async =>
      patch('/orders/$id/status', {'status': status});
  Future<dynamic> cancelOrder(int id, {String reason = ''}) async =>
      post('/orders/$id/cancel', {'reason': reason});
  Future<dynamic> addPayment(int orderId, Map<String, dynamic> data) async =>
      post('/orders/$orderId/payment', data);
  Future<dynamic> holdOrder(int orderId) async =>
      post('/orders/$orderId/hold', {});
  Future<dynamic> deleteOrder(int id) async => delete('/orders/$id');
  Future<dynamic> getOrderReceipt(int id) async => get('/orders/$id/receipt');

  // ── KOT ───────────────────────────────────────────────────────────────────

  Future<dynamic> getKots({String? status}) async =>
      get('/kots', query: status != null ? {'status': status} : null);
  Future<dynamic> updateKotStatus(int id, String status) async =>
      patch('/kots/$id/status', {'status': status});

  // ── TABLES ────────────────────────────────────────────────────────────────

  Future<dynamic> getTables({int? sectionId}) async => get('/tables',
      query: sectionId != null ? {'section_id': '$sectionId'} : null);
  Future<dynamic> createTable(Map<String, dynamic> data) async =>
      post('/tables', data);
  Future<dynamic> updateTable(int id, Map<String, dynamic> data) async =>
      put('/tables/$id', data);
  Future<dynamic> updateTableStatus(int id, String status) async =>
      patch('/tables/$id/status', {'status': status});
  Future<dynamic> deleteTable(int id) async => delete('/tables/$id');

  // ── SECTIONS ──────────────────────────────────────────────────────────────

  Future<dynamic> getSections() async => get('/sections');
  Future<dynamic> createSection(Map<String, dynamic> data) async =>
      post('/sections', data);
  Future<dynamic> updateSection(int id, Map<String, dynamic> data) async =>
      put('/sections/$id', data);
  Future<dynamic> deleteSection(int id) async => delete('/sections/$id');

  // ── CUSTOMERS ─────────────────────────────────────────────────────────────

  Future<dynamic> getCustomers({String? search}) async =>
      get('/customers', query: search != null ? {'search': search} : null);
  Future<dynamic> getCustomer(int id) async => get('/customers/$id');
  Future<dynamic> getCustomerOrders(int id) async =>
      get('/customers/$id/orders');
  Future<dynamic> createCustomer(Map<String, dynamic> data) async =>
      post('/customers', data);
  Future<dynamic> updateCustomer(int id, Map<String, dynamic> data) async =>
      put('/customers/$id', data);
  Future<dynamic> deleteCustomer(int id) async => delete('/customers/$id');

  // ── STAFF ─────────────────────────────────────────────────────────────────

  Future<dynamic> getStaff({String? role}) async =>
      get('/staff', query: role != null ? {'role': role} : null);
  Future<dynamic> createStaff(Map<String, dynamic> data) async =>
      post('/staff', data);
  Future<dynamic> updateStaff(int id, Map<String, dynamic> data) async =>
      put('/staff/$id', data);
  Future<dynamic> deleteStaff(int id) async => delete('/staff/$id');
  Future<dynamic> getRoles() async => get('/staff/roles');
  Future<dynamic> getStaffPermissions() async => get('/staff/permissions');
  Future<dynamic> createRole(Map<String, dynamic> data) async =>
      post('/staff/roles', data);
  Future<dynamic> updateRole(int id, Map<String, dynamic> data) async =>
      put('/staff/roles/$id', data);
  Future<dynamic> deleteRole(int id) async => delete('/staff/roles/$id');

  // ── INVENTORY ─────────────────────────────────────────────────────────────

  Future<dynamic> getInventory() async => get('/inventory');
  Future<dynamic> getLowStockAlerts() async =>
      get('/inventory/alerts/low-stock');
  Future<dynamic> createInventoryItem(Map<String, dynamic> data) async =>
      post('/inventory', data);
  Future<dynamic> updateInventoryItem(
          int id, Map<String, dynamic> data) async =>
      put('/inventory/$id', data);
  Future<dynamic> adjustStock(int id, String mode, double qty) async =>
      post('/inventory/$id/adjust', {'mode': mode, 'quantity': qty});
  Future<dynamic> deleteInventoryItem(int id) async => delete('/inventory/$id');

  // ── VENDORS & PURCHASE ORDERS ─────────────────────────────────────────────

  Future<dynamic> getVendors() async => get('/vendors');
  Future<dynamic> createVendor(Map<String, dynamic> data) async =>
      post('/vendors', data);
  Future<dynamic> updateVendor(int id, Map<String, dynamic> data) async =>
      put('/vendors/$id', data);
  Future<dynamic> deleteVendor(int id) async => delete('/vendors/$id');
  Future<dynamic> getPurchaseOrders() async => get('/purchase-orders');
  Future<dynamic> createPurchaseOrder(Map<String, dynamic> data) async =>
      post('/purchase-orders', data);
  Future<dynamic> receivePurchaseOrder(int id, List items) async =>
      post('/purchase-orders/$id/receive', {'items': items});

  // ── EXPENSES ──────────────────────────────────────────────────────────────

  Future<dynamic> getExpenses({String? from, String? to}) async =>
      get('/expenses',
          query: {if (from != null) 'from': from, if (to != null) 'to': to});
  Future<dynamic> createExpense(Map<String, dynamic> data) async =>
      post('/expenses', data);

  // ── REPORTS ───────────────────────────────────────────────────────────────

  Future<dynamic> getSalesReport({String? from, String? to}) async =>
      get('/reports/sales', query: {
        if (from != null) 'date_from': from,
        if (to != null) 'date_to': to
      });
  Future<dynamic> getTopItems({String? from, String? to}) async =>
      get('/reports/items', query: {
        if (from != null) 'date_from': from,
        if (to != null) 'date_to': to
      });
  Future<dynamic> getGstReport({String? from, String? to}) async =>
      get('/reports/gst', query: {
        if (from != null) 'date_from': from,
        if (to != null) 'date_to': to
      });
  Future<dynamic> getPaymentReport({String? from, String? to}) async =>
      get('/reports/payments', query: {
        if (from != null) 'date_from': from,
        if (to != null) 'date_to': to
      });
  Future<dynamic> getShiftReport(String date) async =>
      get('/reports/shift', query: {'date': date});
  Future<dynamic> getConsolidatedReport({String? from, String? to}) async =>
      get('/admin/reports/consolidated', query: {
        if (from != null) 'date_from': from,
        if (to != null) 'date_to': to
      });

  // ── SHIFTS ────────────────────────────────────────────────────────────────

  Future<dynamic> getCurrentShift() async => get('/shifts/current');
  Future<dynamic> openShift(double cash) async =>
      post('/shifts/open', {'opening_cash': cash});
  Future<dynamic> closeShift(int id, double cash, {String notes = ''}) async =>
      post('/shifts/$id/close', {'closing_cash': cash, 'notes': notes});

  // ── DISCOUNTS ─────────────────────────────────────────────────────────────

  Future<dynamic> getDiscounts() async => get('/discounts');
  Future<dynamic> createDiscount(Map<String, dynamic> data) async =>
      post('/discounts', data);
  Future<dynamic> updateDiscount(int id, Map<String, dynamic> data) async =>
      put('/discounts/$id', data);
  Future<dynamic> deleteDiscount(int id) async => delete('/discounts/$id');

  // ── PRINTERS ──────────────────────────────────────────────────────────────

  Future<dynamic> getPrinters() async => get('/printers');
  Future<dynamic> createPrinter(Map<String, dynamic> data) async =>
      post('/printers', data);
  Future<dynamic> updatePrinter(int id, Map<String, dynamic> data) async =>
      put('/printers/$id', data);
  Future<dynamic> deletePrinter(int id) async => delete('/printers/$id');

  // ── NOTIFICATIONS ─────────────────────────────────────────────────────────

  Future<dynamic> getNotifications({bool unreadOnly = false}) async =>
      get('/notifications', query: {'unread_only': unreadOnly ? '1' : '0'});
  Future<dynamic> markAllRead() async => patch('/notifications/read-all');

  // ── RESTAURANT SETTINGS ───────────────────────────────────────────────────

  Future<dynamic> getRestaurantSettings(int restaurantId) async =>
      get('/restaurant-settings/$restaurantId');
  Future<dynamic> updateRestaurantSettings(
          int restaurantId, Map<String, dynamic> data) async =>
      put('/restaurant-settings/$restaurantId', data);

  // ── BILLING ───────────────────────────────────────────────────────────────

  Future<dynamic> getBillingInfo() async => get('/billing');

  // ── SUPER ADMIN ───────────────────────────────────────────────────────────

  Future<dynamic> getSaRestaurants() async => get('/admin/restaurants');
  Future<dynamic> getSaMessages() async => get('/admin/messages');
  Future<dynamic> sendSaMessage(Map<String, dynamic> data) async =>
      post('/admin/messages', data);
  Future<dynamic> getSaDemoRequests() async => get('/admin/demo-requests');
  Future<dynamic> getSaFeatures(int restaurantId) async =>
      get('/admin/restaurants/$restaurantId/features');
  Future<dynamic> saveSaFeatures(
          int restaurantId, List<String> features) async =>
      post('/admin/restaurants/$restaurantId/features',
          {'enabled_features': features});
  Future<dynamic> getSaPlans() async => get('/admin/plans');
  Future<dynamic> getSaAuditLog() async => get('/admin/audit');
}

// ── Exception ─────────────────────────────────────────────────────────────

class ApiException implements Exception {
  final String message;
  final int statusCode;
  ApiException(this.message, this.statusCode);
  @override
  String toString() => message;
}

// ── Response helpers ──────────────────────────────────────────────────────

List<Map<String, dynamic>> asList(dynamic res) {
  if (res == null) return [];
  if (res is List) return List<Map<String, dynamic>>.from(res.whereType<Map>());
  if (res is Map) {
    final d = res['data'];
    if (d is List) return List<Map<String, dynamic>>.from(d.whereType<Map>());
    if (d is Map && d['data'] is List)
      return List<Map<String, dynamic>>.from(
          (d['data'] as List).whereType<Map>());
  }
  return [];
}

Map<String, dynamic> asMap(dynamic res) {
  if (res == null) return {};
  if (res is Map<String, dynamic>) {
    final d = res['data'];
    if (d is Map<String, dynamic>) return d;
    return res;
  }
  return {};
}
