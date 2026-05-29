import 'package:flutter/material.dart';
import '../../utils/theme.dart';
import '../../widgets/shared_widgets.dart';
import '../../services/api_service.dart';

class VendorsScreen extends StatefulWidget {
  const VendorsScreen({super.key});
  @override State<VendorsScreen> createState() => _VendorsScreenState();
}

class _VendorsScreenState extends State<VendorsScreen> {
  final _api = ApiService.instance;
  List<Map<String, dynamic>> _vendors = [];
  bool _loading = true;
  final _search = TextEditingController();
  List<Map<String, dynamic>> _filtered = [];

  @override void initState() { super.initState(); _load(); _search.addListener(_filter); }
  @override void dispose() { _search.dispose(); super.dispose(); }

  Future<void> _load() async {
    setState(() => _loading = true);
    try { _vendors = List<Map<String,dynamic>>.from(asList(await _api.getVendors())); _filter(); }
    catch (e) { _showErr('$e'); }
    setState(() => _loading = false);
  }

  void _filter() {
    final q = _search.text.trim().toLowerCase();
    setState(() => _filtered = q.isEmpty ? _vendors : _vendors.where((v) => (v['name'] as String? ?? '').toLowerCase().contains(q) || (v['phone'] as String? ?? '').contains(q)).toList());
  }

  Future<void> _delete(Map<String, dynamic> v) async {
    if (await confirmDelete(context, v['name'])) {
      try { await _api.deleteVendor(v['id'] as int); await _load(); } catch (e) { _showErr('$e'); }
    }
  }

  void _showErr(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m), backgroundColor: AppTheme.red));
  void _openForm([Map<String, dynamic>? v]) => showModalBottomSheet(context: context, isScrollControlled: true, useSafeArea: true, builder: (_) => _VendorForm(vendor: v, onSaved: _load));

  final _colors = [AppTheme.primary, AppTheme.accent, AppTheme.blue, AppTheme.purple, AppTheme.yellow];

  @override
  Widget build(BuildContext context) => Scaffold(
    
    appBar: AppBar(title: Text('Vendors'), actions: [IconButton(icon:  Icon(Icons.refresh), onPressed: _load)]),
    floatingActionButton: FloatingActionButton.extended(onPressed: () => _openForm(), backgroundColor: AppTheme.primary, icon: const Icon(Icons.add, color: Colors.white), label: const Text('Add Vendor', style: TextStyle(color: Colors.white))),
    body: Column(children: [
      Container(color: Theme.of(context).colorScheme.surface, padding: const EdgeInsets.all(12), child: AppSearchBar(controller: _search, hint: 'Search vendors…', onClear: () { _search.clear(); _filter(); })),
      Expanded(
        child: _loading ? const Center(child: CircularProgressIndicator())
          : _filtered.isEmpty ? EmptyState(message: 'No vendors yet', icon: Icons.store_outlined, actionLabel: 'Add Vendor', onAction: () => _openForm())
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 80),
              itemCount: _filtered.length, separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (_, i) {
                final v = _filtered[i];
                final color = _colors[i % _colors.length];
                return Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: Theme.of(context).dividerColor)),
                  child: Row(children: [
                    AvatarCircle(name: v['name'] ?? '?', color: color, size: 44),
                    SizedBox(width: 12),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(v['name'] ?? '', style: TextStyle(fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.onSurface)),
                      if (v['phone'] != null) Text(v['phone'], style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38), fontSize: 12)),
                      if (v['email'] != null) Text(v['email'], style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38), fontSize: 12)),
                      if (v['category'] != null) Text(v['category'], style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38), fontSize: 11)),
                    ])),
                    PopupMenuButton<String>(
                      onSelected: (val) { if (val == 'edit') _openForm(v); if (val == 'delete') _delete(v); },
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'edit', child: ListTile(leading: Icon(Icons.edit_outlined), title: Text('Edit'), dense: true)),
                        PopupMenuItem(value: 'delete', child: ListTile(leading: Icon(Icons.delete_outline, color: AppTheme.red), title: Text('Delete', style: TextStyle(color: AppTheme.red)), dense: true)),
                      ],
                    ),
                  ]),
                );
              }),
      ),
    ]),
  );
}

class _VendorForm extends StatefulWidget {
  final Map<String, dynamic>? vendor; final VoidCallback onSaved;
  const _VendorForm({this.vendor, required this.onSaved});
  @override State<_VendorForm> createState() => _VendorFormState();
}
class _VendorFormState extends State<_VendorForm> {
  final _api = ApiService.instance;
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController(), _phone = TextEditingController(), _email = TextEditingController(), _address = TextEditingController(), _category = TextEditingController(), _gst = TextEditingController();
  bool _saving = false;

  @override void initState() { super.initState(); final v = widget.vendor; if (v != null) { _name.text=v['name']??''; _phone.text=v['phone']??''; _email.text=v['email']??''; _address.text=v['address']??''; _category.text=v['category']??''; _gst.text=v['gst_number']??''; } }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    final data = {'name':_name.text.trim(),'phone':_phone.text.trim(),'email':_email.text.trim(),'address':_address.text.trim(),'category':_category.text.trim(),'gst_number':_gst.text.trim()};
    try {
      if (widget.vendor != null) await _api.updateVendor(widget.vendor!['id'] as int, data);
      else await _api.createVendor(data);
      widget.onSaved(); if (mounted) Navigator.pop(context);
    } catch (e) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e'), backgroundColor: AppTheme.red)); }
    setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
    child: SingleChildScrollView(padding: const EdgeInsets.all(20), child: Form(key: _form, child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(widget.vendor == null ? 'Add Vendor' : 'Edit Vendor', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)), IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context))]),
      const SizedBox(height: 16),
      FormFieldWrapper(label: 'Vendor Name', required: true, child: TextFormField(controller: _name, validator: (v) => v!.isEmpty ? 'Required' : null, decoration: const InputDecoration(hintText: 'e.g. Fresh Farms'))),
      FormFieldWrapper(label: 'Category', child: TextFormField(controller: _category, decoration: const InputDecoration(hintText: 'e.g. Vegetables, Dairy'))),
      Row(children: [Expanded(child: FormFieldWrapper(label: 'Phone', child: TextFormField(controller: _phone, keyboardType: TextInputType.phone))), const SizedBox(width: 12), Expanded(child: FormFieldWrapper(label: 'GST Number', child: TextFormField(controller: _gst)))]),
      FormFieldWrapper(label: 'Email', child: TextFormField(controller: _email, keyboardType: TextInputType.emailAddress)),
      FormFieldWrapper(label: 'Address', child: TextFormField(controller: _address, maxLines: 2)),
      SizedBox(width: double.infinity, child: ElevatedButton(onPressed: _saving ? null : _save, child: Text(widget.vendor == null ? 'Add Vendor' : 'Save Changes'))),
    ]))),
  );
}
