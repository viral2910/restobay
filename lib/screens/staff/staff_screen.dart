import 'package:flutter/material.dart';
import '../../utils/theme.dart';
import '../../widgets/shared_widgets.dart';
import '../../services/api_service.dart';
import '../../utils/safe_convert.dart';

class StaffScreen extends StatefulWidget {
  const StaffScreen({super.key});
  @override
  State<StaffScreen> createState() => _StaffScreenState();
}

class _StaffScreenState extends State<StaffScreen>
    with SingleTickerProviderStateMixin {
  final _api = ApiService.instance;
  late TabController _tabs;

  List<Map<String, dynamic>> _staff = [];
  List<Map<String, dynamic>> _roles = [];
  List<Map<String, dynamic>> _permissions = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
    _tabs.addListener(() => setState(() {}));
    _load();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final results = await Future.wait([
        _api.getStaff(),
        _api.getRoles(),
        _api.getStaffPermissions(),
      ]);
      _staff = List<Map<String, dynamic>>.from(asList(results[0]));
      _roles = List<Map<String, dynamic>>.from(asList(results[1]));
      _permissions = List<Map<String, dynamic>>.from(asList(results[2]));
    } catch (e) {
      _showErr('$e');
    }
    setState(() => _loading = false);
  }

  void _showErr(String m) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(m), backgroundColor: AppTheme.red));
  void _showOk(String m) => ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(m), backgroundColor: AppTheme.accent));

  Map<String, dynamic>? _roleFor(String slug) {
    try {
      return _roles.firstWhere((r) => r['slug'] == slug);
    } catch (_) {
      return null;
    }
  }

  Color _roleColor(String slug) {
    final r = _roleFor(slug);
    if (r == null) return AppTheme.text3;
    try {
      final hex = (r['color'] as String).replaceAll('#', '');
      return Color(int.parse('FF$hex', radix: 16));
    } catch (_) {
      return AppTheme.text3;
    }
  }

  Future<void> _deleteStaff(Map<String, dynamic> s) async {
    if (await confirmDelete(context, s['name'])) {
      try {
        await _api.deleteStaff(toInt(s['id']));
        await _load();
        _showOk('${s['name']} removed');
      } catch (e) {
        _showErr('$e');
      }
    }
  }

  Future<void> _deleteRole(Map<String, dynamic> role) async {
    if (await confirmDelete(context, role['name'])) {
      try {
        await _api.deleteRole(toInt(role['id']));
        await _load();
        _showOk('Role deleted');
      } catch (e) {
        _showErr('$e');
      }
    }
  }

  void _openAddStaff() => showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (_) => _StaffForm(
          roles: _roles,
          onSaved: (data) async {
            try {
              await _api.createStaff(data);
              await _load();
              _showOk('Staff added');
            } catch (e) {
              _showErr('$e');
            }
          },
        ),
      );

  void _openEditStaff(Map<String, dynamic> s) => showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (_) => _StaffForm(
          staff: s,
          roles: _roles,
          onSaved: (data) async {
            try {
              await _api.updateStaff(toInt(s['id']), data);
              await _load();
              _showOk('Staff updated');
            } catch (e) {
              _showErr('$e');
            }
          },
        ),
      );

  void _openAddRole() => showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (_) => _RoleForm(
          permissions: _permissions,
          onSaved: (data) async {
            try {
              await _api.createRole(data);
              await _load();
              _showOk('Role created');
            } catch (e) {
              _showErr('$e');
            }
          },
        ),
      );

  void _openEditRole(Map<String, dynamic> role) => showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (_) => _RoleForm(
          role: role,
          permissions: _permissions,
          onSaved: (data) async {
            try {
              await _api.updateRole(toInt(role['id']), data);
              await _load();
              _showOk('Role updated');
            } catch (e) {
              _showErr('$e');
            }
          },
          onDelete: role['is_system'] == 1 || role['is_system'] == true
              ? null
              : () async {
                  Navigator.pop(context);
                  await _deleteRole(role);
                },
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      
      appBar: AppBar(
        title: const Text('Staff Management'),
        bottom: TabBar(
          controller: _tabs,
          labelColor: AppTheme.primary,
          indicatorColor: AppTheme.primary,
          tabs: const [
            Tab(text: 'Staff'),
            Tab(text: 'Roles'),
          ],
        ),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _load),
        ],
      ),
      floatingActionButton: _tabs.index == 0
          ? FloatingActionButton.extended(
              onPressed: _openAddStaff,
              backgroundColor: AppTheme.primary,
              icon: const Icon(Icons.person_add_outlined, color: Colors.white),
              label: const Text('Add Staff',
                  style: TextStyle(color: Colors.white)),
            )
          : FloatingActionButton.extended(
              onPressed: _openAddRole,
              backgroundColor: AppTheme.primary,
              icon: const Icon(Icons.shield_outlined, color: Colors.white),
              label:
                  const Text('Add Role', style: TextStyle(color: Colors.white)),
            ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              controller: _tabs,
              children: [_buildStaff(), _buildRoles()],
            ),
    );
  }

  // ── Staff Tab ─────────────────────────────────────────────────────────────

  Widget _buildStaff() {
    if (_staff.isEmpty) {
      return EmptyState(
        message: 'No staff added yet',
        icon: Icons.people_outline,
        actionLabel: 'Add Staff',
        onAction: _openAddStaff,
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 100),
      itemCount: _staff.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (_, i) {
        final s = _staff[i];
        final role = _roleFor(s['role']?.toString() ?? '');
        final color = _roleColor(s['role']?.toString() ?? '');
        final icon = role?['icon']?.toString() ?? '👤';
        final roleName =
            role?['name']?.toString() ?? s['role']?.toString() ?? '';
        final isActive = s['is_active'] == true || s['is_active'] == 1;

        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Theme.of(context).dividerColor),
          ),
          child: Row(children: [
            // Avatar
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: color.withOpacity(0.15),
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Text(
                  (s['name'] as String? ?? '?').substring(0, 1).toUpperCase(),
                  style: TextStyle(
                      color: color, fontSize: 20, fontWeight: FontWeight.w800),
                ),
              ),
            ),
            SizedBox(width: 12),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Text(s['name'] ?? '',
                          style: const TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 15)),
                       SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: color.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text('$icon $roleName',
                            style: TextStyle(
                                color: color,
                                fontSize: 11,
                                fontWeight: FontWeight.w700)),
                      ),
                    ]),
                    const SizedBox(height: 4),
                    Row(children: [
                      Text('PIN: ••••',
                          style:
                              TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38), fontSize: 12)),
                      SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 1),
                        decoration: BoxDecoration(
                          color: isActive
                              ? AppTheme.accent.withOpacity(0.1)
                              : AppTheme.red.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          isActive ? 'Active' : 'Inactive',
                          style: TextStyle(
                              color: isActive ? AppTheme.accent : AppTheme.red,
                              fontSize: 10,
                              fontWeight: FontWeight.w700),
                        ),
                      ),
                    ]),
                  ]),
            ),
            // Actions
            Row(mainAxisSize: MainAxisSize.min, children: [
              IconButton(
                icon:  Icon(Icons.edit_outlined,
                    size: 18, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
                onPressed: () => _openEditStaff(s),
              ),
              IconButton(
                icon: const Icon(Icons.delete_outline,
                    size: 18, color: AppTheme.red),
                onPressed: () => _deleteStaff(s),
              ),
            ]),
          ]),
        );
      },
    );
  }

  // ── Roles Tab ─────────────────────────────────────────────────────────────

  Widget _buildRoles() {
    if (_roles.isEmpty) {
      return EmptyState(
        message: 'No roles found',
        icon: Icons.shield_outlined,
        actionLabel: 'Add Role',
        onAction: _openAddRole,
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 100),
      children: [
        Text(
          'Roles & Permissions — tap a role to edit its permissions',
          style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38), fontSize: 11),
        ),
        const SizedBox(height: 12),
        // Role cards grid
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: _roles.map((role) {
            Color color = AppTheme.primary;
            try {
              final hex = (role['color'] as String).replaceAll('#', '');
              color = Color(int.parse('FF$hex', radix: 16));
            } catch (_) {}
            final permCount = (role['permission_ids'] as List? ?? []).length;
            final isSystem =
                role['is_system'] == 1 || role['is_system'] == true;

            return GestureDetector(
              onTap: () => _openEditRole(role),
              child: Container(
                width: (MediaQuery.of(context).size.width - 44) / 2,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: color.withOpacity(0.3), width: 1.5),
                ),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(role['icon']?.toString() ?? '👤',
                          style: const TextStyle(fontSize: 22)),
                      SizedBox(height: 6),
                      Text(role['name'] ?? '',
                          style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                              color: color)),
                       SizedBox(height: 2),
                      Text(
                        '$permCount permissions'
                        '${!isSystem ? ' · Custom' : ''}',
                        style: TextStyle(
                            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38), fontSize: 10),
                      ),
                    ]),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
}

// ── Staff Form ────────────────────────────────────────────────────────────────

class _StaffForm extends StatefulWidget {
  final Map<String, dynamic>? staff;
  final List<Map<String, dynamic>> roles;
  final Future<void> Function(Map<String, dynamic>) onSaved;

  const _StaffForm({this.staff, required this.roles, required this.onSaved});

  @override
  State<_StaffForm> createState() => _StaffFormState();
}

class _StaffFormState extends State<_StaffForm> {
  final _name = TextEditingController();
  final _pin = TextEditingController();
  String? _role;
  bool _isActive = true;
  bool _saving = false;
  bool _pinVisible = false;

  // Deduplicated roles list — keyed by slug to eliminate duplicates
  late final List<Map<String, dynamic>> _uniqueRoles;

  bool get _isEdit => widget.staff != null;

  @override
  void initState() {
    super.initState();

    // Build a deduplicated roles list by slug
    _uniqueRoles = {for (final r in widget.roles) r['slug']?.toString(): r}
        .values
        .where((r) => r['slug'] != null)
        .toList();

    final s = widget.staff;
    if (s != null) {
      _name.text = s['name'] ?? '';
      final roleSlug = s['role']?.toString();
      // Only assign _role if the slug actually exists in the unique list
      _role = _uniqueRoles.any((r) => r['slug'] == roleSlug) ? roleSlug : null;
      _isActive = s['is_active'] == true || s['is_active'] == 1;
    } else if (_uniqueRoles.isNotEmpty) {
      _role = _uniqueRoles.first['slug']?.toString();
    }
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) return;
    if (_role == null) return;
    if (!_isEdit && _pin.text.length < 4) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('PIN must be at least 4 digits'),
          backgroundColor: AppTheme.red));
      return;
    }
    setState(() => _saving = true);
    final data = <String, dynamic>{
      'name': _name.text.trim(),
      'role': _role,
      'is_active': _isActive ? 1 : 0,
      if (_pin.text.isNotEmpty) 'passcode': _pin.text,
    };
    try {
      await widget.onSaved(data);
      if (mounted) Navigator.pop(context);
    } catch (_) {}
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
                      Text(_isEdit ? 'Edit Staff' : 'Add Staff Member',
                          style: const TextStyle(
                              fontSize: 18, fontWeight: FontWeight.w800)),
                      IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.pop(context)),
                    ]),
                const SizedBox(height: 16),

                // Name (only on add)
                if (!_isEdit) ...[
                  FormFieldWrapper(
                      label: 'Full Name',
                      required: true,
                      child: TextField(
                          controller: _name,
                          decoration: const InputDecoration(
                              hintText: 'e.g. Viral Shah'))),
                  const SizedBox(height: 4),
                ],

                // Role — uses _uniqueRoles to prevent duplicate value assertion
                FormFieldWrapper(
                    label: 'Role',
                    required: true,
                    child: DropdownButtonFormField<String>(
                      value: _role,
                      items: _uniqueRoles
                          .map((r) => DropdownMenuItem<String>(
                                value: r['slug']!.toString(),
                                child: Text(
                                    '${r['icon'] ?? '👤'} ${r['name'] ?? ''}'),
                              ))
                          .toList(),
                      onChanged: (v) => setState(() => _role = v),
                    )),

                // Status (edit only)
                if (_isEdit)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Row(children: [
                      const Expanded(
                          child: Text('Active',
                              style: TextStyle(fontWeight: FontWeight.w600))),
                      Switch(
                          value: _isActive,
                          onChanged: (v) => setState(() => _isActive = v),
                          activeColor: AppTheme.accent),
                    ]),
                  ),

                // PIN
                FormFieldWrapper(
                    label: _isEdit
                        ? 'New PIN (leave blank to keep current)'
                        : 'Login PIN',
                    required: !_isEdit ? false : false,
                    child: TextField(
                      controller: _pin,
                      obscureText: !_pinVisible,
                      keyboardType: TextInputType.number,
                      maxLength: 10,
                      decoration: InputDecoration(
                        hintText: _isEdit ? 'Leave blank to keep' : '4 digits',
                        counterText: '',
                        suffixIcon: IconButton(
                          icon: Icon(_pinVisible
                              ? Icons.visibility_off
                              : Icons.visibility),
                          onPressed: () =>
                              setState(() => _pinVisible = !_pinVisible),
                        ),
                      ),
                    )),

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
                          : Text(_isEdit ? 'Save Changes' : 'Add Staff'),
                    )),
              ]),
        ),
      );
}

// ── Role Form ─────────────────────────────────────────────────────────────────

class _RoleForm extends StatefulWidget {
  final Map<String, dynamic>? role;
  final List<Map<String, dynamic>> permissions;
  final Future<void> Function(Map<String, dynamic>) onSaved;
  final VoidCallback? onDelete;

  const _RoleForm({
    this.role,
    required this.permissions,
    required this.onSaved,
    this.onDelete,
  });

  @override
  State<_RoleForm> createState() => _RoleFormState();
}

class _RoleFormState extends State<_RoleForm> {
  final _name = TextEditingController();
  final _icon = TextEditingController();
  String _color = '#6b7280';
  Set<int> _selectedPermIds = {};
  bool _saving = false;

  bool get _isEdit => widget.role != null;
  bool get _isSystem =>
      widget.role?['is_system'] == 1 || widget.role?['is_system'] == true;

  @override
  void initState() {
    super.initState();
    final r = widget.role;
    if (r != null) {
      _name.text = r['name'] ?? '';
      _icon.text = r['icon'] ?? '👤';
      _color = r['color']?.toString() ?? '#6b7280';
      _selectedPermIds = Set<int>.from(
          (r['permission_ids'] as List? ?? []).map((e) => toInt(e)));
    }
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) return;
    setState(() => _saving = true);
    final data = <String, dynamic>{
      'name': _name.text.trim(),
      'icon': _icon.text.trim(),
      'color': _color,
      'permissions': _selectedPermIds.toList(),
    };
    try {
      await widget.onSaved(data);
      if (mounted) Navigator.pop(context);
    } catch (_) {}
    setState(() => _saving = false);
  }

  // Group permissions by group field
  Map<String, List<Map<String, dynamic>>> get _grouped {
    final map = <String, List<Map<String, dynamic>>>{};
    for (final p in widget.permissions) {
      final g = p['group']?.toString() ?? 'Other';
      map.putIfAbsent(g, () => []).add(p);
    }
    return map;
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
                          _isEdit
                              ? '${widget.role?['icon'] ?? ''} Edit: ${widget.role?['name'] ?? ''}'
                              : 'Create New Role',
                          style: const TextStyle(
                              fontSize: 18, fontWeight: FontWeight.w800)),
                      IconButton(
                          icon: Icon(Icons.close),
                          onPressed: () => Navigator.pop(context)),
                    ]),
                 SizedBox(height: 16),

                // System role notice
                if (_isSystem)
                  Container(
                    padding: const EdgeInsets.all(10),
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(
                      color: AppTheme.primary.withOpacity(0.06),
                      borderRadius: BorderRadius.circular(8),
                      border:
                          Border.all(color: AppTheme.primary.withOpacity(0.2)),
                    ),
                    child: const Row(children: [
                      Icon(Icons.info_outline,
                          color: AppTheme.primary, size: 14),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'System roles cannot be renamed or deleted, but you can change their permissions.',
                          style:
                              TextStyle(color: AppTheme.primary, fontSize: 11),
                        ),
                      ),
                    ]),
                  ),

                // Name + Icon + Color (non-system only)
                if (!_isSystem) ...[
                  Row(children: [
                    Expanded(
                      flex: 3,
                      child: FormFieldWrapper(
                          label: 'Role Name',
                          required: true,
                          child: TextField(
                              controller: _name,
                              decoration: const InputDecoration(
                                  hintText: 'e.g. Supervisor'))),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FormFieldWrapper(
                          label: 'Icon',
                          child: TextField(
                              controller: _icon,
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontSize: 20),
                              decoration:
                                  const InputDecoration(hintText: '👤'))),
                    ),
                  ]),
                  // Color picker row
                  FormFieldWrapper(
                      label: 'Color',
                      child: Row(children: [
                        for (final c in [
                          '#f59e0b',
                          '#6366f1',
                          '#10b981',
                          '#3b82f6',
                          '#ef4444',
                          '#6b7280',
                          '#ec4899',
                          '#f97316',
                        ])
                          GestureDetector(
                            onTap: () => setState(() => _color = c),
                            child: Container(
                              width: 28,
                              height: 28,
                              margin: const EdgeInsets.only(right: 6),
                              decoration: BoxDecoration(
                                color: Color(int.parse(
                                    'FF${c.replaceAll('#', '')}',
                                    radix: 16)),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: _color == c
                                      ? Colors.white
                                      : Colors.transparent,
                                  width: 2,
                                ),
                                boxShadow: _color == c
                                    ? [
                                        BoxShadow(
                                            color: Colors.black26,
                                            blurRadius: 4)
                                      ]
                                    : null,
                              ),
                            ),
                          ),
                      ])),
                ],

                // Permissions
                const Text('Permissions',
                    style:
                        TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                const SizedBox(height: 8),
                Container(
                  decoration: BoxDecoration(
                    color: Theme.of(context).scaffoldBackgroundColor,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Theme.of(context).dividerColor),
                  ),
                  padding: const EdgeInsets.all(12),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ..._grouped.entries.map((entry) => Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.only(
                                        top: 8, bottom: 4),
                                    child: Text(
                                      entry.key.toUpperCase(),
                                      style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                          color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38),
                                          letterSpacing: 0.5),
                                    ),
                                  ),
                                  ...entry.value.map((perm) {
                                    final pid = toInt(perm['id']);
                                    final isDashboard =
                                        perm['key'] == 'dashboard';
                                    final selected = isDashboard ||
                                        _selectedPermIds.contains(pid);
                                    return GestureDetector(
                                      onTap: isDashboard
                                          ? null
                                          : () => setState(() {
                                                if (_selectedPermIds
                                                    .contains(pid)) {
                                                  _selectedPermIds.remove(pid);
                                                } else {
                                                  _selectedPermIds.add(pid);
                                                }
                                              }),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                            vertical: 4),
                                        child: Row(children: [
                                          SizedBox(
                                            width: 20,
                                            height: 20,
                                            child: Checkbox(
                                              value: selected,
                                              onChanged: isDashboard
                                                  ? null
                                                  : (v) => setState(() {
                                                        if (v == true) {
                                                          _selectedPermIds
                                                              .add(pid);
                                                        } else {
                                                          _selectedPermIds
                                                              .remove(pid);
                                                        }
                                                      }),
                                              activeColor: AppTheme.accent,
                                              materialTapTargetSize:
                                                  MaterialTapTargetSize
                                                      .shrinkWrap,
                                            ),
                                          ),
                                          const SizedBox(width: 10),
                                          Text(perm['label'] ?? '',
                                              style: const TextStyle(
                                                  fontSize: 13)),
                                        ]),
                                      ),
                                    );
                                  }),
                                ])),
                        SizedBox(height: 4),
                         Text('Dashboard is always enabled',
                            style:
                                TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38), fontSize: 11)),
                      ]),
                ),

                const SizedBox(height: 20),

                // Delete button for custom roles
                if (widget.onDelete != null)
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: widget.onDelete,
                      icon: const Icon(Icons.delete_outline,
                          color: AppTheme.red, size: 16),
                      label: const Text('Delete Role',
                          style: TextStyle(color: AppTheme.red)),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: AppTheme.red),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                if (widget.onDelete != null) const SizedBox(height: 10),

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
                          : Text(_isEdit ? 'Save Permissions' : 'Create Role'),
                    )),
              ]),
        ),
      );
}
