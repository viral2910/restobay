import 'package:flutter/material.dart';
import '../../utils/theme.dart';
import '../../widgets/shared_widgets.dart';
import '../../services/api_service.dart';

class TablesScreen extends StatefulWidget {
  const TablesScreen({super.key});
  @override State<TablesScreen> createState() => _TablesScreenState();
}
class _TablesScreenState extends State<TablesScreen> {
  final _api = ApiService.instance;
  List<Map<String,dynamic>> _tables = [], _sections = [];
  bool _loading = true;
  int? _sectionFilter;

  @override void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await Future.wait([_api.getTables(), _api.getSections()]);
      _tables = List<Map<String,dynamic>>.from(asList(res[0]));
      _sections = List<Map<String,dynamic>>.from(asList(res[1]));
    } catch (e) { _showErr('$e'); }
    setState(() => _loading = false);
  }

  List<Map<String,dynamic>> get _filtered => _sectionFilter == null ? _tables : _tables.where((t) => t['section_id'] == _sectionFilter).toList();

  Future<void> _updateStatus(Map<String,dynamic> t, String status) async {
    try { await _api.updateTableStatus(t['id'] as int, status); await _load(); } catch (e) { _showErr('$e'); }
  }

  Future<void> _delete(Map<String,dynamic> t) async {
    if (await confirmDelete(context, t['table_number']?.toString() ?? t['name']?.toString() ?? '')) {
      try { await _api.deleteTable(t['id'] as int); await _load(); } catch (e) { _showErr('$e'); }
    }
  }

  void _showErr(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m), backgroundColor: AppTheme.red));
  void _openTableForm([Map<String,dynamic>? t]) => showModalBottomSheet(context: context, isScrollControlled: true, useSafeArea: true, builder: (_) => _TableForm(table: t, sections: _sections, onSaved: _load));
  void _openSectionForm([Map<String,dynamic>? s]) => showModalBottomSheet(context: context, isScrollControlled: true, useSafeArea: true, builder: (_) => _SectionForm(section: s, onSaved: _load));

  Color _color(String s) => s == 'available' ? AppTheme.accent : s == 'occupied' ? AppTheme.red : AppTheme.yellow;
  IconData _icon(String s) => s == 'available' ? Icons.check_circle : s == 'occupied' ? Icons.people : Icons.bookmark;

  @override
  Widget build(BuildContext context) {
    final available = _tables.where((t) => t['status'] == 'available').length;
    final occupied = _tables.where((t) => t['status'] == 'occupied').length;
    final reserved = _tables.where((t) => t['status'] == 'reserved').length;

    return Scaffold(
      
      appBar: AppBar(title: Text('Floor Plan'), actions: [
        IconButton(icon:  Icon(Icons.add_box_outlined), onPressed: () => _openSectionForm(), tooltip: 'Add Section'),
        IconButton(icon: const Icon(Icons.refresh), onPressed: _load),
      ]),
      floatingActionButton: FloatingActionButton.extended(onPressed: () => _openTableForm(), backgroundColor: AppTheme.primary, icon: const Icon(Icons.add, color: Colors.white), label: const Text('Add Table', style: TextStyle(color: Colors.white))),
      body: _loading ? const Center(child: CircularProgressIndicator()) : Column(children: [
        Container(color: Theme.of(context).colorScheme.surface, padding: const EdgeInsets.all(16), child: Row(children: [
          _Legend(color: AppTheme.accent, label: 'Available', count: available),
          SizedBox(width: 20),
          _Legend(color: AppTheme.red, label: 'Occupied', count: occupied),
           SizedBox(width: 20),
          _Legend(color: AppTheme.yellow, label: 'Reserved', count: reserved),
          const Spacer(),
          Text('${_tables.length} total', style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38), fontSize: 12)),
        ])),
        if (_sections.isNotEmpty)
          Container(color: Theme.of(context).colorScheme.surface, padding: const EdgeInsets.fromLTRB(12,0,12,12), child: SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [
            _SChip(label: 'All', selected: _sectionFilter == null, onTap: () => setState(() => _sectionFilter = null)),
            ..._sections.map((s) => _SChip(label: s['name'] ?? '', selected: _sectionFilter == s['id'], onTap: () => setState(() => _sectionFilter = s['id'] as int?), onEdit: () => _openSectionForm(s))),
          ]))),
        Expanded(
          child: _filtered.isEmpty
            ? EmptyState(message: 'No tables found', icon: Icons.table_restaurant_outlined, actionLabel: 'Add Table', onAction: () => _openTableForm())
            : GridView.builder(
                padding: const EdgeInsets.all(16),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, childAspectRatio: 1, crossAxisSpacing: 12, mainAxisSpacing: 12),
                itemCount: _filtered.length,
                itemBuilder: (_, i) {
                  final t = _filtered[i];
                  final status = t['status'] as String? ?? 'available';
                  final color = _color(status);
                  return GestureDetector(
                    onTap: () => _showMenu(t),
                    child: Container(
                      decoration: BoxDecoration(color: color.withOpacity(0.08), borderRadius: BorderRadius.circular(16), border: Border.all(color: color.withOpacity(0.4), width: 2)),
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Icon(_icon(status), color: color, size: 28),
                        SizedBox(height: 6),
                        Text(t['table_number']?.toString() ?? t['name']?.toString() ?? '?', style: TextStyle(fontWeight: FontWeight.w800, color: color, fontSize: 13)),
                        Text('${t['capacity'] ?? 0} seats', style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38), fontSize: 10)),
                        const SizedBox(height: 4),
                        Container(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2), decoration: BoxDecoration(color: color.withOpacity(0.15), borderRadius: BorderRadius.circular(4)), child: Text(status, style: TextStyle(color: color, fontSize: 9, fontWeight: FontWeight.w700))),
                      ]),
                    ),
                  );
                }),
        ),
      ]),
    );
  }

  void _showMenu(Map<String,dynamic> t) => showModalBottomSheet(context: context, builder: (_) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
    ListTile(title: Text(t['table_number']?.toString() ?? t['name']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w800)), subtitle: Text('${t['capacity'] ?? 0} seats'), trailing: StatusBadge(t['status'] ?? 'available')),
    const Divider(),
    ListTile(leading: const Icon(Icons.check_circle, color: AppTheme.accent), title: const Text('Mark Available'), onTap: () { Navigator.pop(context); _updateStatus(t, 'available'); }),
    ListTile(leading: const Icon(Icons.people, color: AppTheme.red), title: const Text('Mark Occupied'), onTap: () { Navigator.pop(context); _updateStatus(t, 'occupied'); }),
    ListTile(leading: const Icon(Icons.bookmark, color: AppTheme.yellow), title: const Text('Mark Reserved'), onTap: () { Navigator.pop(context); _updateStatus(t, 'reserved'); }),
    const Divider(),
    ListTile(leading: const Icon(Icons.edit_outlined), title: const Text('Edit Table'), onTap: () { Navigator.pop(context); _openTableForm(t); }),
    ListTile(leading: const Icon(Icons.delete_outline, color: AppTheme.red), title: const Text('Delete', style: TextStyle(color: AppTheme.red)), onTap: () { Navigator.pop(context); _delete(t); }),
  ])));
}

class _Legend extends StatelessWidget {
  final Color color; final String label; final int count;
  const _Legend({required this.color, required this.label, required this.count});
  @override Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [Container(width: 10, height: 10, decoration: BoxDecoration(color: color, shape: BoxShape.circle)), SizedBox(width: 4), Text('$count $label', style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)))]);
}

class _SChip extends StatelessWidget {
  final String label; final bool selected; final VoidCallback onTap; final VoidCallback? onEdit;
  const _SChip({required this.label, required this.selected, required this.onTap, this.onEdit});
  @override Widget build(BuildContext context) => Padding(padding: const EdgeInsets.only(right: 6), child: GestureDetector(onTap: onTap, child: Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6), decoration: BoxDecoration(color: selected ? AppTheme.primary : AppTheme.surface, borderRadius: BorderRadius.circular(20), border: Border.all(color: selected ? AppTheme.primary : AppTheme.border)), child: Row(mainAxisSize: MainAxisSize.min, children: [Text(label, style: TextStyle(color: selected ? Colors.white : AppTheme.text2, fontSize: 12, fontWeight: selected ? FontWeight.w700 : FontWeight.w500)), if (onEdit != null && selected) ...[const SizedBox(width: 4), GestureDetector(onTap: onEdit, child: Icon(Icons.edit, size: 12, color: selected ? Colors.white70 : AppTheme.text3))]]))));
}

class _TableForm extends StatefulWidget {
  final Map<String,dynamic>? table; final List<Map<String,dynamic>> sections; final VoidCallback onSaved;
  const _TableForm({this.table, required this.sections, required this.onSaved});
  @override State<_TableForm> createState() => _TableFormState();
}
class _TableFormState extends State<_TableForm> {
  final _api = ApiService.instance;
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController(), _capacity = TextEditingController(text: '4');
  int? _sectionId; bool _saving = false;

  @override void initState() { super.initState(); if (widget.table != null) { _name.text = widget.table!['table_number']?.toString() ?? widget.table!['name']?.toString() ?? ''; _capacity.text = '${widget.table!['capacity'] ?? 4}'; _sectionId = widget.table!['section_id'] as int?; } }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    final data = {'table_number': _name.text.trim(), 'capacity': int.tryParse(_capacity.text) ?? 4, 'section_id': _sectionId, 'status': 'available'};
    try {
      if (widget.table != null) await _api.updateTable(widget.table!['id'] as int, data);
      else await _api.createTable(data);
      widget.onSaved(); if (mounted) Navigator.pop(context);
    } catch (e) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e'), backgroundColor: AppTheme.red)); }
    setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
    child: SingleChildScrollView(padding: const EdgeInsets.all(20), child: Form(key: _form, child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(widget.table == null ? 'Add Table' : 'Edit Table', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)), IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context))]),
      const SizedBox(height: 16),
      FormFieldWrapper(label: 'Table Number', required: true, child: TextFormField(controller: _name, decoration: const InputDecoration(hintText: 'e.g. T-01'), validator: (v) => v!.isEmpty ? 'Required' : null)),
      FormFieldWrapper(label: 'Capacity', child: TextFormField(controller: _capacity, keyboardType: TextInputType.number, decoration: const InputDecoration(hintText: '4'))),
      FormFieldWrapper(label: 'Section', child: DropdownButtonFormField<int>(value: _sectionId, items: widget.sections.map((s) => DropdownMenuItem<int>(value: s['id'] as int, child: Text(s['name'] ?? ''))).toList(), onChanged: (v) => setState(() => _sectionId = v), decoration: const InputDecoration(hintText: 'Select section'))),
      SizedBox(width: double.infinity, child: ElevatedButton(onPressed: _saving ? null : _save, child: Text(widget.table == null ? 'Add Table' : 'Save'))),
    ]))),
  );
}

class _SectionForm extends StatefulWidget {
  final Map<String,dynamic>? section; final VoidCallback onSaved;
  const _SectionForm({this.section, required this.onSaved});
  @override State<_SectionForm> createState() => _SectionFormState();
}
class _SectionFormState extends State<_SectionForm> {
  final _api = ApiService.instance;
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  bool _saving = false;

  @override void initState() { super.initState(); if (widget.section != null) _name.text = widget.section!['name'] ?? ''; }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    final data = {'name': _name.text.trim()};
    try {
      if (widget.section != null) await _api.updateSection(widget.section!['id'] as int, data);
      else await _api.createSection(data);
      widget.onSaved(); if (mounted) Navigator.pop(context);
    } catch (e) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e'), backgroundColor: AppTheme.red)); }
    setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
    child: SingleChildScrollView(padding: const EdgeInsets.all(20), child: Form(key: _form, child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(widget.section == null ? 'Add Section' : 'Edit Section', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)), IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context))]),
      const SizedBox(height: 16),
      FormFieldWrapper(label: 'Section Name', required: true, child: TextFormField(controller: _name, decoration: const InputDecoration(hintText: 'e.g. Ground Floor'), validator: (v) => v!.isEmpty ? 'Required' : null)),
      SizedBox(width: double.infinity, child: ElevatedButton(onPressed: _saving ? null : _save, child: Text(widget.section == null ? 'Add Section' : 'Save'))),
    ]))),
  );
}
