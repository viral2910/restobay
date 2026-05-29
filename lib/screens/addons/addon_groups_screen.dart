import 'package:flutter/material.dart';
import '../../utils/theme.dart';
import '../../widgets/shared_widgets.dart';
import '../../services/api_service.dart';

class AddonGroupsScreen extends StatefulWidget {
  const AddonGroupsScreen({super.key});
  @override
  State<AddonGroupsScreen> createState() => _AddonGroupsScreenState();
}

class _AddonGroupsScreenState extends State<AddonGroupsScreen> {
  final _api = ApiService.instance;
  List<Map<String, dynamic>> _groups = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await _api.getAddonGroups();
      _groups = List<Map<String, dynamic>>.from(asList(res));
    } catch (e) {
      _showErr('$e');
    }
    setState(() => _loading = false);
  }

  Future<void> _delete(Map<String, dynamic> g) async {
    if (await confirmDelete(context, g['name'])) {
      try {
        await _api.deleteAddonGroup(g['id'] as int);
        await _load();
      } catch (e) {
        _showErr('$e');
      }
    }
  }

  void _showErr(String m) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(m), backgroundColor: AppTheme.red));
  void _openForm([Map<String, dynamic>? g]) => showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _AddonGroupForm(group: g, onSaved: _load));

  @override
  Widget build(BuildContext context) => Scaffold(
        
        appBar: AppBar(title: const Text('Addon Groups'), actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _load)
        ]),
        floatingActionButton: FloatingActionButton.extended(
            onPressed: () => _openForm(),
            backgroundColor: AppTheme.primary,
            icon: const Icon(Icons.add, color: Colors.white),
            label:
                const Text('Add Group', style: TextStyle(color: Colors.white))),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _groups.isEmpty
                ? EmptyState(
                    message:
                        'No addon groups yet.\nCreate groups like "Choose Drink" or "Choose Size"',
                    icon: Icons.playlist_add,
                    actionLabel: 'Add Group',
                    onAction: () => _openForm())
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 80),
                    itemCount: _groups.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (_, i) {
                      final g = _groups[i];
                      final options = List<Map<String, dynamic>>.from(
                          g['addons'] ?? g['options'] ?? []);
                      final selType =
                          g['selection_type']?.toString() ?? 'pick_one';
                      final isRequired =
                          g['is_required'] == 1 || g['is_required'] == true;
                      return Container(
                        decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.surface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Theme.of(context).dividerColor)),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Header
                              Padding(
                                padding: const EdgeInsets.all(14),
                                child: Row(children: [
                                  Expanded(
                                      child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                        Row(children: [
                                          Text(g['name'] ?? '',
                                              style: TextStyle(
                                                  fontWeight: FontWeight.w800,
                                                  fontSize: 15,
                                                  color: Theme.of(context).colorScheme.onSurface)),
                                          SizedBox(width: 8),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 8, vertical: 3),
                                            decoration: BoxDecoration(
                                                color: isRequired
                                                    ? AppTheme.red
                                                        .withOpacity(0.1)
                                                    : AppTheme.text3
                                                        .withOpacity(0.1),
                                                borderRadius:
                                                    BorderRadius.circular(20)),
                                            child: Text(
                                                isRequired
                                                    ? 'Required'
                                                    : 'Optional',
                                                style: TextStyle(
                                                    color: isRequired
                                                        ? AppTheme.red
                                                        : AppTheme.text3,
                                                    fontSize: 10,
                                                    fontWeight:
                                                        FontWeight.w700)),
                                          ),
                                        ]),
                                         SizedBox(height: 4),
                                        Text(_selTypeLabel(selType),
                                            style: TextStyle(
                                                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38),
                                                fontSize: 12)),
                                      ])),
                                  IconButton(
                                      icon: Icon(Icons.edit_outlined,
                                          size: 18),
                                      onPressed: () => _openForm(g)),
                                  IconButton(
                                      icon:  Icon(Icons.delete_outline,
                                          size: 18, color: AppTheme.red),
                                      onPressed: () => _delete(g)),
                                ]),
                              ),
                              // Options
                              if (options.isNotEmpty) ...[
                                const Divider(height: 1),
                                Padding(
                                  padding:
                                      const EdgeInsets.fromLTRB(14, 10, 14, 14),
                                  child: Wrap(
                                    spacing: 8,
                                    runSpacing: 6,
                                    children: options
                                        .map((opt) => Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 10,
                                                      vertical: 5),
                                              decoration: BoxDecoration(
                                                  color: Theme.of(context).scaffoldBackgroundColor,
                                                  borderRadius:
                                                      BorderRadius.circular(8),
                                                  border: Border.all(
                                                      color: Theme.of(context).dividerColor)),
                                              child: Row(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    Text(opt['name'] ?? '',
                                                        style: const TextStyle(
                                                            color:
                                                                AppTheme.text1,
                                                            fontSize: 12,
                                                            fontWeight:
                                                                FontWeight
                                                                    .w600)),
                                                    if ((opt['price'] as num? ??
                                                            0) >
                                                        0) ...[
                                                      const SizedBox(width: 4),
                                                      Text('+₹${opt['price']}',
                                                          style: const TextStyle(
                                                              color: AppTheme
                                                                  .accent,
                                                              fontSize: 11)),
                                                    ],
                                                  ]),
                                            ))
                                        .toList(),
                                  ),
                                ),
                              ],
                            ]),
                      );
                    }),
      );

  String _selTypeLabel(String type) {
    switch (type) {
      case 'pick_one':
        return '☝️ Pick One (Radio)';
      case 'pick_many':
        return '☑️ Pick Many (Checkbox)';
      case 'pick_min_max':
        return '🔢 Min/Max Selection';
      default:
        return type;
    }
  }
}

class _AddonGroupForm extends StatefulWidget {
  final Map<String, dynamic>? group;
  final VoidCallback onSaved;
  const _AddonGroupForm({this.group, required this.onSaved});
  @override
  State<_AddonGroupForm> createState() => _AddonGroupFormState();
}

class _AddonGroupFormState extends State<_AddonGroupForm> {
  final _api = ApiService.instance;
  final _name = TextEditingController();
  String _selType = 'pick_one';
  bool _required = false;
  int _minSel = 0, _maxSel = 1;
  bool _saving = false;

  // Options list
  final List<Map<String, dynamic>> _options = [];
  final _optName = TextEditingController();
  final _optPrice = TextEditingController(text: '0');

  @override
  void initState() {
    super.initState();
    final g = widget.group;
    if (g != null) {
      _name.text = g['name'] ?? '';
      _selType = g['selection_type']?.toString() ?? 'pick_one';
      _required = g['is_required'] == 1 || g['is_required'] == true;
      _minSel = g['min_select'] as int? ?? 0;
      _maxSel = g['max_select'] as int? ?? 1;
      _options.addAll(
          List<Map<String, dynamic>>.from(g['addons'] ?? g['options'] ?? []));
    }
  }

  void _addOption() {
    final name = _optName.text.trim();
    if (name.isEmpty) return;
    setState(() {
      _options
          .add({'name': name, 'price': double.tryParse(_optPrice.text) ?? 0});
      _optName.clear();
      _optPrice.text = '0';
    });
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) return;
    setState(() => _saving = true);
    final data = {
      'name': _name.text.trim(),
      'selection_type': _selType,
      'is_required': _required ? 1 : 0,
      'min_select': _minSel,
      'max_select': _maxSel,
      'addons': _options,
    };
    try {
      if (widget.group != null)
        await _api.updateAddonGroup(widget.group!['id'] as int, data);
      else
        await _api.createAddonGroup(data);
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
                          widget.group == null
                              ? 'Add Addon Group'
                              : 'Edit Addon Group',
                          style: const TextStyle(
                              fontSize: 18, fontWeight: FontWeight.w800)),
                      IconButton(
                          icon: Icon(Icons.close),
                          onPressed: () => Navigator.pop(context)),
                    ]),
                 SizedBox(height: 16),
                FormFieldWrapper(
                    label: 'Group Name',
                    required: true,
                    child: TextField(
                        controller: _name,
                        decoration: const InputDecoration(
                            hintText: 'e.g. Choose Drink'))),
                FormFieldWrapper(
                    label: 'Selection Type',
                    child: Column(children: [
                      ...[
                        [
                          'pick_one',
                          '☝️ Pick One',
                          'Customer picks exactly one option'
                        ],
                        [
                          'pick_many',
                          '☑️ Pick Many',
                          'Customer picks any number'
                        ],
                        [
                          'pick_min_max',
                          '🔢 Min / Max',
                          'Set min and max limits'
                        ],
                      ].map((t) => GestureDetector(
                            onTap: () => setState(() => _selType = t[0]),
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: _selType == t[0]
                                    ? AppTheme.primary.withOpacity(0.08)
                                    : AppTheme.surface,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                    color: _selType == t[0]
                                        ? AppTheme.primary
                                        : AppTheme.border,
                                    width: _selType == t[0] ? 2 : 1),
                              ),
                              child: Row(children: [
                                Text(t[1],
                                    style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color: _selType == t[0]
                                            ? AppTheme.primary
                                            : AppTheme.text1)),
                                const SizedBox(width: 8),
                                Expanded(
                                    child: Text(t[2],
                                        style: TextStyle(
                                            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38),
                                            fontSize: 12))),
                                if (_selType == t[0])
                                  const Icon(Icons.check_circle,
                                      color: AppTheme.primary, size: 18),
                              ]),
                            ),
                          )),
                    ])),
                if (_selType == 'pick_min_max')
                  Row(children: [
                    Expanded(
                        child: FormFieldWrapper(
                            label: 'Min',
                            child: TextField(
                                decoration:
                                    InputDecoration(hintText: '$_minSel'),
                                keyboardType: TextInputType.number,
                                onChanged: (v) => setState(
                                    () => _minSel = int.tryParse(v) ?? 0)))),
                    const SizedBox(width: 12),
                    Expanded(
                        child: FormFieldWrapper(
                            label: 'Max',
                            child: TextField(
                                decoration:
                                    InputDecoration(hintText: '$_maxSel'),
                                keyboardType: TextInputType.number,
                                onChanged: (v) => setState(
                                    () => _maxSel = int.tryParse(v) ?? 1)))),
                  ]),
                Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Required?',
                          style: TextStyle(fontWeight: FontWeight.w600)),
                      Switch(
                          value: _required,
                          onChanged: (v) => setState(() => _required = v),
                          activeColor: AppTheme.primary),
                    ]),
                const SizedBox(height: 8),
                const Text('Options',
                    style:
                        TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                const SizedBox(height: 8),
                // Option builder
                Row(children: [
                  Expanded(
                      child: TextField(
                          controller: _optName,
                          decoration: const InputDecoration(
                              hintText: 'Option name', isDense: true))),
                  const SizedBox(width: 8),
                  SizedBox(
                      width: 80,
                      child: TextField(
                          controller: _optPrice,
                          decoration: const InputDecoration(
                              hintText: 'Price ₹', isDense: true),
                          keyboardType: TextInputType.number)),
                  const SizedBox(width: 8),
                  ElevatedButton(
                      onPressed: _addOption,
                      style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 10)),
                      child: const Text('Add')),
                ]),
                const SizedBox(height: 10),
                if (_options.isNotEmpty)
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: _options
                        .asMap()
                        .entries
                        .map((e) => Chip(
                              label: Text(
                                  '${e.value['name']}${(e.value['price'] as num? ?? 0) > 0 ? ' +₹${e.value['price']}' : ''}'),
                              onDeleted: () =>
                                  setState(() => _options.removeAt(e.key)),
                              
                            ))
                        .toList(),
                  ),
                const SizedBox(height: 20),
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
                          : Text(
                              widget.group == null ? 'Create Group' : 'Save'),
                    )),
              ]),
        ),
      );
}
