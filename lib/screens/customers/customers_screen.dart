import 'package:flutter/material.dart';
import '../../utils/theme.dart';
import '../../widgets/shared_widgets.dart';
import '../../services/api_service.dart';
import '../../utils/safe_convert.dart';

class CustomersScreen extends StatefulWidget {
  const CustomersScreen({super.key});
  @override
  State<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends State<CustomersScreen> {
  final _api = ApiService.instance;
  List<Map<String, dynamic>> _customers = [], _filtered = [];
  bool _loading = true;
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
    _search.addListener(_filter);
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      _customers =
          List<Map<String, dynamic>>.from(asList(await _api.getCustomers()));
      _filter();
    } catch (e) {
      _showErr('$e');
    }
    setState(() => _loading = false);
  }

  void _filter() {
    final q = _search.text.trim().toLowerCase();
    setState(() => _filtered = q.isEmpty
        ? _customers
        : _customers
            .where((c) =>
                (c['name'] as String? ?? '').toLowerCase().contains(q) ||
                (c['phone'] as String? ?? '').contains(q) ||
                (c['email'] as String? ?? '').toLowerCase().contains(q))
            .toList());
  }

  Future<void> _delete(Map<String, dynamic> c) async {
    if (await confirmDelete(context, c['name'])) {
      try {
        await (c['id']) ?? 0;
        await _load();
      } catch (e) {
        _showErr('$e');
      }
    }
  }

  void _showErr(String m) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(m), backgroundColor: AppTheme.red));
  void _openForm([Map<String, dynamic>? c]) => showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _CustomerForm(customer: c, onSaved: _load));

  final _colors = [
    AppTheme.primary,
    AppTheme.accent,
    AppTheme.blue,
    AppTheme.purple,
    AppTheme.yellow
  ];

  @override
  Widget build(BuildContext context) => Scaffold(
        
        appBar: AppBar(title: Text('Customers'), actions: [
          IconButton(icon:  Icon(Icons.refresh), onPressed: _load)
        ]),
        floatingActionButton: FloatingActionButton.extended(
            onPressed: () => _openForm(),
            backgroundColor: AppTheme.primary,
            icon: const Icon(Icons.person_add, color: Colors.white),
            label: const Text('Add Customer',
                style: TextStyle(color: Colors.white))),
        body: Column(children: [
          Container(
              color: Theme.of(context).colorScheme.surface,
              padding: const EdgeInsets.all(12),
              child: AppSearchBar(
                  controller: _search,
                  hint: 'Search name, phone, email…',
                  onClear: () {
                    _search.clear();
                    _filter();
                  })),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _filtered.isEmpty
                    ? EmptyState(
                        message: 'No customers found',
                        icon: Icons.people_outline,
                        actionLabel: 'Add Customer',
                        onAction: () => _openForm())
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(12, 8, 12, 80),
                        itemCount: _filtered.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (_, i) {
                          final c = _filtered[i];
                          final color = _colors[i % _colors.length];
                          return Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                                color: Theme.of(context).colorScheme.surface,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Theme.of(context).dividerColor)),
                            child: Row(children: [
                              AvatarCircle(
                                  name: c['name'] ?? '?',
                                  color: color,
                                  size: 44),
                              SizedBox(width: 12),
                              Expanded(
                                  child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                    Text(c['name'] ?? '',
                                        style: TextStyle(
                                            fontWeight: FontWeight.w700,
                                            color: Theme.of(context).colorScheme.onSurface)),
                                    if (c['phone'] != null)
                                      Text(c['phone'],
                                          style: TextStyle(
                                              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38),
                                              fontSize: 12)),
                                    if (c['email'] != null)
                                      Text(c['email'],
                                          style: TextStyle(
                                              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38),
                                              fontSize: 12)),
                                  ])),
                              Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                      color: AppTheme.blue.withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(6)),
                                  child: Text(
                                      '${c['total_orders'] ?? c['orders_count'] ?? 0} orders',
                                      style: const TextStyle(
                                          color: AppTheme.blue,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700))),
                              PopupMenuButton<String>(
                                  onSelected: (v) {
                                    if (v == 'edit') _openForm(c);
                                    if (v == 'delete') _delete(c);
                                  },
                                  itemBuilder: (_) => const [
                                        PopupMenuItem(
                                            value: 'edit',
                                            child: ListTile(
                                                leading:
                                                    Icon(Icons.edit_outlined),
                                                title: Text('Edit'),
                                                dense: true)),
                                        PopupMenuItem(
                                            value: 'delete',
                                            child: ListTile(
                                                leading: Icon(
                                                    Icons.delete_outline,
                                                    color: AppTheme.red),
                                                title: Text('Delete',
                                                    style: TextStyle(
                                                        color: AppTheme.red)),
                                                dense: true)),
                                      ]),
                            ]),
                          );
                        }),
          ),
        ]),
      );
}

class _CustomerForm extends StatefulWidget {
  final Map<String, dynamic>? customer;
  final VoidCallback onSaved;
  const _CustomerForm({this.customer, required this.onSaved});
  @override
  State<_CustomerForm> createState() => _CustomerFormState();
}

class _CustomerFormState extends State<_CustomerForm> {
  final _api = ApiService.instance;
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController(),
      _phone = TextEditingController(),
      _email = TextEditingController(),
      _address = TextEditingController();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final c = widget.customer;
    if (c != null) {
      _name.text = c['name'] ?? '';
      _phone.text = c['phone'] ?? '';
      _email.text = c['email'] ?? '';
      _address.text = c['address'] ?? '';
    }
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    final data = {
      'name': _name.text.trim(),
      'phone': _phone.text.trim(),
      'email': _email.text.trim(),
      'address': _address.text.trim()
    };
    try {
      if (widget.customer != null)
        await _api.updateCustomer(widget.customer!['id'] as int, data);
      else
        await _api.createCustomer(data);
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
                                widget.customer == null
                                    ? 'Add Customer'
                                    : 'Edit Customer',
                                style: const TextStyle(
                                    fontSize: 18, fontWeight: FontWeight.w800)),
                            IconButton(
                                icon: const Icon(Icons.close),
                                onPressed: () => Navigator.pop(context))
                          ]),
                      const SizedBox(height: 16),
                      FormFieldWrapper(
                          label: 'Full Name',
                          required: true,
                          child: TextFormField(
                              controller: _name,
                              validator: (v) => v!.isEmpty ? 'Required' : null,
                              decoration: const InputDecoration(
                                  hintText: 'e.g. Arjun Sharma'))),
                      FormFieldWrapper(
                          label: 'Phone',
                          child: TextFormField(
                              controller: _phone,
                              keyboardType: TextInputType.phone,
                              decoration: const InputDecoration(
                                  hintText: '98765 43210'))),
                      FormFieldWrapper(
                          label: 'Email',
                          child: TextFormField(
                              controller: _email,
                              keyboardType: TextInputType.emailAddress,
                              decoration: const InputDecoration(
                                  hintText: 'email@example.com'))),
                      FormFieldWrapper(
                          label: 'Address',
                          child: TextFormField(
                              controller: _address,
                              maxLines: 2,
                              decoration: const InputDecoration(
                                  hintText: 'City, State'))),
                      SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                              onPressed: _saving ? null : _save,
                              child: Text(widget.customer == null
                                  ? 'Add Customer'
                                  : 'Save Changes'))),
                    ]))),
      );
}
