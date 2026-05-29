import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._internal();
  static Database? _db;

  DatabaseHelper._internal();

  Future<Database> get db async {
    _db ??= await _initDb();
    return _db!;
  }

  Future<Database> _initDb() async {
    final path = join(await getDatabasesPath(), 'restaurant.db');
    return openDatabase(path, version: 1, onCreate: _onCreate);
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE categories (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        description TEXT,
        sort_order INTEGER DEFAULT 0,
        is_active INTEGER DEFAULT 1,
        created_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE menu_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        description TEXT,
        category_id INTEGER,
        price REAL NOT NULL,
        tax_rate REAL DEFAULT 0,
        prep_time INTEGER DEFAULT 0,
        type TEXT DEFAULT 'veg',
        is_available INTEGER DEFAULT 1,
        is_featured INTEGER DEFAULT 0,
        image_url TEXT,
        created_at TEXT,
        FOREIGN KEY(category_id) REFERENCES categories(id)
      )
    ''');

    await db.execute('''
      CREATE TABLE sections (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        created_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE tables (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        section_id INTEGER,
        capacity INTEGER DEFAULT 4,
        status TEXT DEFAULT 'available',
        created_at TEXT,
        FOREIGN KEY(section_id) REFERENCES sections(id)
      )
    ''');

    await db.execute('''
      CREATE TABLE customers (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        phone TEXT,
        email TEXT,
        address TEXT,
        total_orders INTEGER DEFAULT 0,
        created_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE staff (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        phone TEXT,
        email TEXT,
        role TEXT DEFAULT 'waiter',
        pin TEXT,
        is_active INTEGER DEFAULT 1,
        created_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE inventory (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        unit TEXT DEFAULT 'kg',
        current_stock REAL DEFAULT 0,
        min_stock REAL DEFAULT 0,
        cost_per_unit REAL DEFAULT 0,
        created_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE orders (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        order_number TEXT NOT NULL,
        type TEXT DEFAULT 'dine_in',
        table_id INTEGER,
        customer_id INTEGER,
        status TEXT DEFAULT 'draft',
        subtotal REAL DEFAULT 0,
        tax REAL DEFAULT 0,
        discount REAL DEFAULT 0,
        total REAL DEFAULT 0,
        payment_method TEXT,
        payment_status TEXT DEFAULT 'pending',
        notes TEXT,
        created_at TEXT,
        FOREIGN KEY(table_id) REFERENCES tables(id),
        FOREIGN KEY(customer_id) REFERENCES customers(id)
      )
    ''');

    await db.execute('''
      CREATE TABLE order_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        order_id INTEGER NOT NULL,
        menu_item_id INTEGER NOT NULL,
        name TEXT NOT NULL,
        price REAL NOT NULL,
        quantity INTEGER DEFAULT 1,
        notes TEXT,
        FOREIGN KEY(order_id) REFERENCES orders(id),
        FOREIGN KEY(menu_item_id) REFERENCES menu_items(id)
      )
    ''');

    // Seed data
    await _seedData(db);
  }

  Future<void> _seedData(Database db) async {
    final now = DateTime.now().toIso8601String();

    // Categories
    await db.insert('categories', {
      'name': 'Starters',
      'description': 'Appetizers and starters',
      'sort_order': 1,
      'is_active': 1,
      'created_at': now
    });
    await db.insert('categories', {
      'name': 'Main Course',
      'description': 'Main dishes',
      'sort_order': 2,
      'is_active': 1,
      'created_at': now
    });
    await db.insert('categories', {
      'name': 'Beverages',
      'description': 'Drinks and beverages',
      'sort_order': 3,
      'is_active': 1,
      'created_at': now
    });
    await db.insert('categories', {
      'name': 'Desserts',
      'description': 'Sweet treats',
      'sort_order': 4,
      'is_active': 1,
      'created_at': now
    });

    // Menu Items
    await db.insert('menu_items', {
      'name': 'Paneer Tikka',
      'description': 'Grilled cottage cheese with spices',
      'category_id': 1,
      'price': 280,
      'tax_rate': 5,
      'prep_time': 15,
      'type': 'veg',
      'is_available': 1,
      'is_featured': 1,
      'created_at': now
    });
    await db.insert('menu_items', {
      'name': 'Chicken Wings',
      'description': 'Crispy fried chicken wings',
      'category_id': 1,
      'price': 320,
      'tax_rate': 5,
      'prep_time': 20,
      'type': 'non_veg',
      'is_available': 1,
      'is_featured': 0,
      'created_at': now
    });
    await db.insert('menu_items', {
      'name': 'Dal Makhani',
      'description': 'Slow cooked black lentils',
      'category_id': 2,
      'price': 260,
      'tax_rate': 5,
      'prep_time': 25,
      'type': 'veg',
      'is_available': 1,
      'is_featured': 1,
      'created_at': now
    });
    await db.insert('menu_items', {
      'name': 'Butter Chicken',
      'description': 'Creamy tomato chicken curry',
      'category_id': 2,
      'price': 380,
      'tax_rate': 5,
      'prep_time': 25,
      'type': 'non_veg',
      'is_available': 1,
      'is_featured': 1,
      'created_at': now
    });
    await db.insert('menu_items', {
      'name': 'Mango Lassi',
      'description': 'Fresh mango yoghurt drink',
      'category_id': 3,
      'price': 120,
      'tax_rate': 0,
      'prep_time': 5,
      'type': 'veg',
      'is_available': 1,
      'is_featured': 0,
      'created_at': now
    });
    await db.insert('menu_items', {
      'name': 'Gulab Jamun',
      'description': 'Soft milk-solid balls in sugar syrup',
      'category_id': 4,
      'price': 150,
      'tax_rate': 0,
      'prep_time': 5,
      'type': 'veg',
      'is_available': 1,
      'is_featured': 0,
      'created_at': now
    });

    // Sections
    await db.insert('sections', {'name': 'Ground Floor', 'created_at': now});
    await db.insert('sections', {'name': 'First Floor', 'created_at': now});
    await db.insert('sections', {'name': 'Terrace', 'created_at': now});

    // Tables
    for (int i = 1; i <= 6; i++) {
      await db.insert('tables', {
        'name': 'T-0$i',
        'section_id': 1,
        'capacity': i % 2 == 0 ? 4 : 2,
        'status': i == 2
            ? 'occupied'
            : i == 4
                ? 'reserved'
                : 'available',
        'created_at': now
      });
    }
    for (int i = 7; i <= 10; i++) {
      await db.insert('tables', {
        'name': 'T-$i',
        'section_id': 2,
        'capacity': 6,
        'status': 'available',
        'created_at': now
      });
    }

    // Customers
    await db.insert('customers', {
      'name': 'Arjun Sharma',
      'phone': '9876543210',
      'email': 'arjun@example.com',
      'address': 'Mumbai',
      'total_orders': 12,
      'created_at': now
    });
    await db.insert('customers', {
      'name': 'Priya Patel',
      'phone': '9123456789',
      'email': 'priya@example.com',
      'address': 'Pune',
      'total_orders': 7,
      'created_at': now
    });
    await db.insert('customers', {
      'name': 'Rahul Mehta',
      'phone': '9988776655',
      'email': 'rahul@example.com',
      'address': 'Delhi',
      'total_orders': 3,
      'created_at': now
    });

    // Staff
    await db.insert('staff', {
      'name': 'Amit Kumar',
      'phone': '9000000001',
      'email': 'amit@rest.com',
      'role': 'manager',
      'pin': '1234',
      'is_active': 1,
      'created_at': now
    });
    await db.insert('staff', {
      'name': 'Sunita Verma',
      'phone': '9000000002',
      'email': 'sunita@rest.com',
      'role': 'waiter',
      'pin': '2222',
      'is_active': 1,
      'created_at': now
    });
    await db.insert('staff', {
      'name': 'Ravi Singh',
      'phone': '9000000003',
      'email': 'ravi@rest.com',
      'role': 'chef',
      'pin': '3333',
      'is_active': 1,
      'created_at': now
    });

    // Inventory
    await db.insert('inventory', {
      'name': 'Tomatoes',
      'unit': 'kg',
      'current_stock': 5,
      'min_stock': 10,
      'cost_per_unit': 40,
      'created_at': now
    });
    await db.insert('inventory', {
      'name': 'Chicken',
      'unit': 'kg',
      'current_stock': 15,
      'min_stock': 5,
      'cost_per_unit': 220,
      'created_at': now
    });
    await db.insert('inventory', {
      'name': 'Paneer',
      'unit': 'kg',
      'current_stock': 3,
      'min_stock': 4,
      'cost_per_unit': 380,
      'created_at': now
    });
    await db.insert('inventory', {
      'name': 'Rice',
      'unit': 'kg',
      'current_stock': 25,
      'min_stock': 10,
      'cost_per_unit': 60,
      'created_at': now
    });
    await db.insert('inventory', {
      'name': 'Cooking Oil',
      'unit': 'L',
      'current_stock': 8,
      'min_stock': 5,
      'cost_per_unit': 150,
      'created_at': now
    });

    // Orders
    await db.insert('orders', {
      'order_number': 'ORD-001',
      'type': 'dine_in',
      'table_id': 1,
      'customer_id': 1,
      'status': 'completed',
      'subtotal': 660,
      'tax': 33,
      'discount': 0,
      'total': 693,
      'payment_method': 'cash',
      'payment_status': 'paid',
      'created_at': now
    });
    await db.insert('order_items', {
      'order_id': 1,
      'menu_item_id': 1,
      'name': 'Paneer Tikka',
      'price': 280,
      'quantity': 1
    });
    await db.insert('order_items', {
      'order_id': 1,
      'menu_item_id': 4,
      'name': 'Butter Chicken',
      'price': 380,
      'quantity': 1
    });

    await db.insert('orders', {
      'order_number': 'ORD-002',
      'type': 'dine_in',
      'table_id': 2,
      'customer_id': 2,
      'status': 'in_progress',
      'subtotal': 500,
      'tax': 25,
      'discount': 0,
      'total': 525,
      'payment_method': null,
      'payment_status': 'pending',
      'created_at': now
    });
    await db.insert('order_items', {
      'order_id': 2,
      'menu_item_id': 3,
      'name': 'Dal Makhani',
      'price': 260,
      'quantity': 1
    });
    await db.insert('order_items', {
      'order_id': 2,
      'menu_item_id': 5,
      'name': 'Mango Lassi',
      'price': 120,
      'quantity': 1
    });
  }

  // ─── Generic CRUD ─────────────────────────────────────────────────────────

  Future<int> insert(String table, Map<String, dynamic> data) async {
    final d = await db;
    return d.insert(table, data, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<List<Map<String, dynamic>>> getAll(String table,
      {String? where, List<dynamic>? whereArgs, String? orderBy}) async {
    final d = await db;
    return d.query(table,
        where: where, whereArgs: whereArgs, orderBy: orderBy ?? 'id DESC');
  }

  Future<Map<String, dynamic>?> getById(String table, int id) async {
    final d = await db;
    final res = await d.query(table, where: 'id = ?', whereArgs: [id]);
    return res.isNotEmpty ? res.first : null;
  }

  Future<int> update(String table, Map<String, dynamic> data, int id) async {
    final d = await db;
    return d.update(table, data, where: 'id = ?', whereArgs: [id]);
  }

  Future<int> delete(String table, int id) async {
    final d = await db;
    return d.delete(table, where: 'id = ?', whereArgs: [id]);
  }

  Future<List<Map<String, dynamic>>> rawQuery(String sql,
      [List<dynamic>? args]) async {
    final d = await db;
    return d.rawQuery(sql, args);
  }

  Future<int?> rawInsert(String sql, [List<dynamic>? args]) async {
    final d = await db;
    return d.rawInsert(sql, args);
  }
}
