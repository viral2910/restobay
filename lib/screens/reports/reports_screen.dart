import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../utils/theme.dart';
import '../../widgets/shared_widgets.dart';
import '../../services/api_service.dart';
import '../../utils/safe_convert.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});
  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabs;
  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 6, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        
        appBar: AppBar(
            title: const Text('Analytics & Reports'),
            bottom: TabBar(
                controller: _tabs,
                isScrollable: true,
                labelColor: AppTheme.primary,
                indicatorColor: AppTheme.primary,
                tabs: const [
                  Tab(text: 'Sales'),
                  Tab(text: 'Payments'),
                  Tab(text: 'GST'),
                  Tab(text: 'Expenses'),
                  Tab(text: 'Shifts'),
                  Tab(text: 'Consolidated')
                ])),
        body: TabBarView(controller: _tabs, children: const [
          _SalesReport(),
          _PaymentsReport(),
          _GstReport(),
          _ExpensesReport(),
          _ShiftsReport(),
          _ConsolidatedReport()
        ]),
      );
}

String _defaultFrom() =>
    '${DateTime.now().year}-${DateTime.now().month.toString().padLeft(2, '0')}-01';
String _defaultToday() => DateTime.now().toIso8601String().substring(0, 10);
double _num(dynamic v) => toDouble(v);

Widget _dateFilterBar(BuildContext context, String from, String to,
    Function(String) onFrom, Function(String) onTo, VoidCallback onApply) {
  return Container(
      color: Theme.of(context).colorScheme.surface,
      padding: const EdgeInsets.all(12),
      child: Row(children: [
        Expanded(
            child: TextField(
                decoration: const InputDecoration(
                    labelText: 'From',
                    isDense: true,
                    prefixIcon: Icon(Icons.calendar_today, size: 16)),
                controller: TextEditingController(text: from),
                onChanged: (v) => onFrom(v))),
        const SizedBox(width: 8),
        Expanded(
            child: TextField(
                decoration: const InputDecoration(
                    labelText: 'To',
                    isDense: true,
                    prefixIcon: Icon(Icons.calendar_today, size: 16)),
                controller: TextEditingController(text: to),
                onChanged: (v) => onTo(v))),
        const SizedBox(width: 8),
        ElevatedButton(
            onPressed: onApply,
            style: ElevatedButton.styleFrom(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10)),
            child: const Text('Apply')),
      ]));
}

// SALES
class _SalesReport extends StatefulWidget {
  const _SalesReport();
  @override
  State<_SalesReport> createState() => _SalesReportState();
}

class _SalesReportState extends State<_SalesReport> {
  final _api = ApiService.instance;
  Map<String, dynamic> _data = {};
  List<dynamic> _top = [];
  bool _loading = false;
  String _from = _defaultFrom(), _to = _defaultToday();
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await _api.getSalesReport(from: _from, to: _to);
      final d = asMap(res);
      _data = Map<String, dynamic>.from(d['totals'] ?? d['summary'] ?? d);
      _top = d['top_items'] ?? [];
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('$e'), backgroundColor: AppTheme.red));
    }
    setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final fmt = NumberFormat('#,##0.00', 'en_IN');
    return Column(children: [
      _dateFilterBar(
          context, _from, _to, (v) => _from = v, (v) => _to = v, _load),
      Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        GridView.count(
                            crossAxisCount: 2,
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            crossAxisSpacing: 12,
                            mainAxisSpacing: 12,
                            childAspectRatio: 1.5,
                            children: [
                              StatCard(
                                  label: 'Total Revenue',
                                  value:
                                      '₹${NumberFormat('#,##0').format(_num(_data['total_sales'] ?? _data['total_revenue'] ?? 0))}',
                                  icon: Icons.currency_rupee,
                                  color: AppTheme.primary),
                              StatCard(
                                  label: 'Total Orders',
                                  value:
                                      '${_data['total_orders'] ?? _data['order_count'] ?? 0}',
                                  icon: Icons.receipt_long,
                                  color: AppTheme.blue),
                              StatCard(
                                  label: 'Avg Order',
                                  value:
                                      '₹${NumberFormat('#,##0').format(_num(_data['avg_order_value'] ?? 0))}',
                                  icon: Icons.trending_up,
                                  color: AppTheme.accent),
                              StatCard(
                                  label: 'Tax Collected',
                                  value:
                                      '₹${NumberFormat('#,##0').format(_num(_data['total_tax'] ?? 0))}',
                                  icon: Icons.percent,
                                  color: AppTheme.yellow),
                            ]),
                        if (_top.isNotEmpty) ...[
                          const SizedBox(height: 20),
                          const Text('Top Selling Items',
                              style: TextStyle(
                                  fontSize: 15, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 10),
                          ..._top.take(10).toList().asMap().entries.map((e) {
                            final item = e.value as Map;
                            final medals = ['🥇', '🥈', '🥉'];
                            final rank =
                                e.key < 3 ? medals[e.key] : '${e.key + 1}.';
                            return Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                    color: Theme.of(context).colorScheme.surface,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: Theme.of(context).dividerColor)),
                                child: Row(children: [
                                  Text(rank,
                                      style: const TextStyle(fontSize: 18)),
                                  SizedBox(width: 10),
                                  Expanded(
                                      child:
                                          Text(item['name']?.toString() ?? '')),
                                  Text(
                                      '${item['total_qty'] ?? item['qty'] ?? 0} sold',
                                      style: TextStyle(
                                          color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38), fontSize: 12)),
                                  const SizedBox(width: 8),
                                  Text(
                                      '₹${fmt.format(_num(item['total_revenue'] ?? item['revenue'] ?? 0))}',
                                      style: const TextStyle(
                                          color: AppTheme.accent,
                                          fontWeight: FontWeight.w700))
                                ]));
                          }),
                        ],
                      ]))),
    ]);
  }
}

// PAYMENTS
class _PaymentsReport extends StatefulWidget {
  const _PaymentsReport();
  @override
  State<_PaymentsReport> createState() => _PaymentsReportState();
}

class _PaymentsReportState extends State<_PaymentsReport> {
  final _api = ApiService.instance;
  List<dynamic> _rows = [];
  Map<String, dynamic> _summary = {};
  bool _loading = false;
  String _from = _defaultFrom(), _to = _defaultToday();
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await _api.getPaymentReport(from: _from, to: _to);
      final d = asMap(res);
      _rows = d['payments'] ?? d['rows'] ?? asList(res);
      _summary = Map<String, dynamic>.from(d['summary'] ?? d['totals'] ?? {});
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('$e'), backgroundColor: AppTheme.red));
    }
    setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final fmt = NumberFormat('#,##0.00', 'en_IN');
    return Column(children: [
      _dateFilterBar(
          context, _from, _to, (v) => _from = v, (v) => _to = v, _load),
      Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (_summary.isNotEmpty) ...[
                          GridView.count(
                              crossAxisCount: 3,
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              crossAxisSpacing: 10,
                              mainAxisSpacing: 10,
                              childAspectRatio: 1.2,
                              children: [
                                StatCard(
                                    label: 'Cash',
                                    value:
                                        '₹${fmt.format(_num(_summary['cash']))}',
                                    icon: Icons.money,
                                    color: AppTheme.accent),
                                StatCard(
                                    label: 'Card',
                                    value:
                                        '₹${fmt.format(_num(_summary['card']))}',
                                    icon: Icons.credit_card,
                                    color: AppTheme.blue),
                                StatCard(
                                    label: 'UPI',
                                    value:
                                        '₹${fmt.format(_num(_summary['upi']))}',
                                    icon: Icons.phone_android,
                                    color: AppTheme.purple),
                              ]),
                          const SizedBox(height: 16),
                        ],
                        const Text('Transactions',
                            style: TextStyle(
                                fontSize: 15, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 10),
                        if (_rows.isEmpty)
                          const EmptyState(
                              message: 'No payment data', icon: Icons.payment)
                        else
                          ..._rows.map((r) {
                            final row = r as Map;
                            return Container(
                                margin: const EdgeInsets.only(bottom: 6),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 10),
                                decoration: BoxDecoration(
                                    color: Theme.of(context).colorScheme.surface,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: Theme.of(context).dividerColor)),
                                child: Row(children: [
                                  Expanded(
                                      child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                        Text(
                                            row['invoice_no']?.toString() ??
                                                row['order_number']
                                                    ?.toString() ??
                                                '#${row['id']}',
                                            style: const TextStyle(
                                                fontWeight: FontWeight.w700)),
                                        Text(
                                            row['payment_method']
                                                    ?.toString()
                                                    .toUpperCase() ??
                                                '—',
                                            style: TextStyle(
                                                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38),
                                                fontSize: 11))
                                      ])),
                                  Text('₹${fmt.format(_num(row['amount']))}',
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w700))
                                ]));
                          }),
                      ]))),
    ]);
  }
}

// GST
class _GstReport extends StatefulWidget {
  const _GstReport();
  @override
  State<_GstReport> createState() => _GstReportState();
}

class _GstReportState extends State<_GstReport> {
  final _api = ApiService.instance;
  List<dynamic> _rows = [];
  Map<String, dynamic> _totals = {};
  bool _loading = false;
  String _from = _defaultFrom(), _to = _defaultToday();
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await _api.getGstReport(from: _from, to: _to);
      final d = asMap(res);
      _rows = d['rows'] ?? d['gst_rows'] ?? asList(res);
      _totals = Map<String, dynamic>.from(d['totals'] ?? {});
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('$e'), backgroundColor: AppTheme.red));
    }
    setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final fmt = NumberFormat('#,##0.00', 'en_IN');
    return Column(children: [
      _dateFilterBar(
          context, _from, _to, (v) => _from = v, (v) => _to = v, _load),
      Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_totals.isNotEmpty) ...[
                        Row(children: [
                          Expanded(
                              child: StatCard(
                                  label: 'Taxable',
                                  value:
                                      '₹${fmt.format(_num(_totals['taxable_amount']))}',
                                  icon: Icons.receipt,
                                  color: AppTheme.blue)),
                          const SizedBox(width: 12),
                          Expanded(
                              child: StatCard(
                                  label: 'GST',
                                  value:
                                      '₹${fmt.format(_num(_totals['total_tax']))}',
                                  icon: Icons.percent,
                                  color: AppTheme.purple))
                        ]),
                        const SizedBox(height: 16)
                      ],
                      const Text('GST Breakdown',
                          style: TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 10),
                      if (_rows.isEmpty)
                        const EmptyState(
                            message: 'No GST data',
                            icon: Icons.receipt_long_outlined)
                      else
                        SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: DataTable(
                                columnSpacing: 20,
                                columns: const [
                                  DataColumn(label: Text('Rate')),
                                  DataColumn(label: Text('Taxable')),
                                  DataColumn(label: Text('CGST')),
                                  DataColumn(label: Text('SGST')),
                                  DataColumn(label: Text('Total'))
                                ],
                                rows: _rows.map((r) {
                                  final row = r as Map;
                                  return DataRow(cells: [
                                    DataCell(Text('${row['tax_rate'] ?? 0}%',
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w600))),
                                    DataCell(Text(
                                        '₹${fmt.format(_num(row['taxable_amount']))}')),
                                    DataCell(Text(
                                        '₹${fmt.format(_num(row['cgst']))}')),
                                    DataCell(Text(
                                        '₹${fmt.format(_num(row['sgst']))}')),
                                    DataCell(Text(
                                        '₹${fmt.format(_num(row['total_tax']))}',
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            color: AppTheme.primary))),
                                  ]);
                                }).toList())),
                    ],
                  ))),
    ]);
  }
}

// EXPENSES
class _ExpensesReport extends StatefulWidget {
  const _ExpensesReport();
  @override
  State<_ExpensesReport> createState() => _ExpensesReportState();
}

class _ExpensesReportState extends State<_ExpensesReport> {
  final _api = ApiService.instance;
  List<dynamic> _expenses = [];
  double _total = 0;
  bool _loading = false;
  String _from = _defaultFrom(), _to = _defaultToday();
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await _api.getExpenses(from: _from, to: _to);
      _expenses = asList(res);
      _total = _expenses.fold(0.0, (s, e) => s + _num((e as Map)['amount']));
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('$e'), backgroundColor: AppTheme.red));
    }
    setState(() => _loading = false);
  }

  void _openAdd() => showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => _ExpenseForm(onSaved: _load));
  @override
  Widget build(BuildContext context) {
    final fmt = NumberFormat('#,##0.00', 'en_IN');
    return Column(children: [
      _dateFilterBar(
          context, _from, _to, (v) => _from = v, (v) => _to = v, _load),
      Container(
          color: Theme.of(context).colorScheme.surface,
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child:
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text('Total: ₹${fmt.format(_total)}',
                style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                    color: AppTheme.primary)),
            ElevatedButton.icon(
                onPressed: _openAdd,
                icon: const Icon(Icons.add, size: 16),
                label: const Text('Add Expense'))
          ])),
      Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _expenses.isEmpty
                  ? const EmptyState(
                      message: 'No expenses for this period',
                      icon: Icons.wallet)
                  : ListView.separated(
                      padding: const EdgeInsets.all(12),
                      itemCount: _expenses.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 6),
                      itemBuilder: (_, i) {
                        final e = _expenses[i] as Map;
                        return Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                                color: Theme.of(context).colorScheme.surface,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: Theme.of(context).dividerColor)),
                            child: Row(children: [
                              Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                      color: AppTheme.red.withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(8)),
                                  child: Icon(Icons.money_off,
                                      color: AppTheme.red, size: 18)),
                               SizedBox(width: 10),
                              Expanded(
                                  child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                    Text(
                                        e['category']?.toString() ??
                                            e['title']?.toString() ??
                                            'Expense',
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w700)),
                                    Text(
                                        e['description']?.toString() ??
                                            e['notes']?.toString() ??
                                            '',
                                        style: TextStyle(
                                            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38),
                                            fontSize: 12)),
                                    Text(
                                        e['date']
                                                ?.toString()
                                                .substring(0, 10) ??
                                            '',
                                        style: TextStyle(
                                            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38),
                                            fontSize: 11))
                                  ])),
                              Text('₹${fmt.format(_num(e['amount']))}',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      color: AppTheme.red))
                            ]));
                      })),
    ]);
  }
}

class _ExpenseForm extends StatefulWidget {
  final VoidCallback onSaved;
  const _ExpenseForm({required this.onSaved});
  @override
  State<_ExpenseForm> createState() => _ExpenseFormState();
}

class _ExpenseFormState extends State<_ExpenseForm> {
  final _api = ApiService.instance;
  final _title = TextEditingController(),
      _amount = TextEditingController(),
      _notes = TextEditingController();
  final _date = TextEditingController(
      text: DateTime.now().toIso8601String().substring(0, 10));
  String _cat = 'Operations';
  bool _saving = false;
  final _cats = [
    'Operations',
    'Utilities',
    'Salaries',
    'Marketing',
    'Maintenance',
    'Food & Supplies',
    'Other'
  ];
  Future<void> _save() async {
    if (_title.text.isEmpty || _amount.text.isEmpty) return;
    setState(() => _saving = true);
    try {
      await _api.createExpense({
        'title': _title.text.trim(),
        'category': _cat,
        'amount': double.tryParse(_amount.text) ?? 0,
        'date': _date.text,
        'notes': _notes.text.trim()
      });
      widget.onSaved();
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted)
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
                      const Text('Add Expense',
                          style: TextStyle(
                              fontSize: 18, fontWeight: FontWeight.w800)),
                      IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.pop(context))
                    ]),
                const SizedBox(height: 16),
                FormFieldWrapper(
                    label: 'Description',
                    required: true,
                    child: TextField(
                        controller: _title,
                        decoration: const InputDecoration(
                            hintText: 'e.g. Electricity bill'))),
                FormFieldWrapper(
                    label: 'Category',
                    child: DropdownButtonFormField<String>(
                        value: _cat,
                        items: _cats
                            .map((c) =>
                                DropdownMenuItem(value: c, child: Text(c)))
                            .toList(),
                        onChanged: (v) => setState(() => _cat = v!))),
                Row(children: [
                  Expanded(
                      child: FormFieldWrapper(
                          label: 'Amount ₹',
                          required: true,
                          child: TextField(
                              controller: _amount,
                              keyboardType: TextInputType.number))),
                  const SizedBox(width: 12),
                  Expanded(
                      child: FormFieldWrapper(
                          label: 'Date', child: TextField(controller: _date)))
                ]),
                FormFieldWrapper(
                    label: 'Notes',
                    child: TextField(controller: _notes, maxLines: 2)),
                SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                        onPressed: _saving ? null : _save,
                        child: const Text('Add Expense'))),
              ])));
}

// SHIFTS
class _ShiftsReport extends StatefulWidget {
  const _ShiftsReport();
  @override
  State<_ShiftsReport> createState() => _ShiftsReportState();
}

class _ShiftsReportState extends State<_ShiftsReport> {
  final _api = ApiService.instance;
  Map<String, dynamic> _shift = {}, _current = {};
  bool _loading = false;
  String _date = _defaultToday();
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await Future.wait(
          [_api.getShiftReport(_date), _api.getCurrentShift()]);
      _shift = asMap(res[0]);
      _current = asMap(res[1]);
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('$e'), backgroundColor: AppTheme.red));
    }
    setState(() => _loading = false);
  }

  Future<void> _openShift() async {
    final ctrl = TextEditingController();
    await showDialog(
        context: context,
        builder: (_) => AlertDialog(
                title: const Text('Open Shift',
                    style: TextStyle(fontWeight: FontWeight.w800)),
                content: TextField(
                    controller: ctrl,
                    keyboardType: TextInputType.number,
                    decoration:
                        const InputDecoration(labelText: 'Opening Cash (₹)')),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cancel')),
                  ElevatedButton(
                      onPressed: () async {
                        Navigator.pop(context);
                        try {
                          await _api.openShift(double.tryParse(ctrl.text) ?? 0);
                          await _load();
                        } catch (e) {
                          if (mounted)
                            ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                                content: Text('$e'),
                                backgroundColor: AppTheme.red));
                        }
                      },
                      child: const Text('Open'))
                ]));
  }

  Future<void> _closeShift() async {
    final id = (toIntOrNull(_current['id']) ?? 0);
    if (id == null) return;
    final ctrl = TextEditingController();
    await showDialog(
        context: context,
        builder: (_) => AlertDialog(
                title: const Text('Close Shift',
                    style: TextStyle(fontWeight: FontWeight.w800)),
                content: TextField(
                    controller: ctrl,
                    keyboardType: TextInputType.number,
                    decoration:
                        const InputDecoration(labelText: 'Closing Cash (₹)')),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cancel')),
                  ElevatedButton(
                      onPressed: () async {
                        Navigator.pop(context);
                        try {
                          await _api.closeShift(
                              id, double.tryParse(ctrl.text) ?? 0);
                          await _load();
                        } catch (e) {
                          if (mounted)
                            ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                                content: Text('$e'),
                                backgroundColor: AppTheme.red));
                        }
                      },
                      child: const Text('Close'),
                      style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.red))
                ]));
  }

  @override
  Widget build(BuildContext context) {
    final fmt = NumberFormat('#,##0.00', 'en_IN');
    final isOpen = _current['status'] == 'open';
    return Column(children: [
      Container(
          color: Theme.of(context).colorScheme.surface,
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            Expanded(
                child: TextField(
                    decoration: const InputDecoration(
                        labelText: 'Date',
                        isDense: true,
                        prefixIcon: Icon(Icons.calendar_today, size: 16)),
                    controller: TextEditingController(text: _date),
                    onChanged: (v) => _date = v,
                    onSubmitted: (_) => _load())),
            SizedBox(width: 8),
            ElevatedButton(onPressed: _load, child:  Text('View')),
            const SizedBox(width: 8),
            ElevatedButton(
                onPressed: isOpen ? _closeShift : _openShift,
                style: ElevatedButton.styleFrom(
                    backgroundColor: isOpen ? AppTheme.red : AppTheme.accent),
                child: Text(isOpen ? 'Close Shift' : 'Open Shift')),
          ])),
      Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (_current.isNotEmpty)
                          Container(
                              padding: const EdgeInsets.all(14),
                              margin: const EdgeInsets.only(bottom: 16),
                              decoration: BoxDecoration(
                                  color: isOpen
                                      ? AppTheme.accent.withOpacity(0.08)
                                      : AppTheme.background,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                      color: isOpen
                                          ? AppTheme.accent
                                          : AppTheme.border)),
                              child: Row(children: [
                                Icon(isOpen ? Icons.lock_open : Icons.lock,
                                    color: isOpen
                                        ? AppTheme.accent
                                        : AppTheme.text3),
                                const SizedBox(width: 10),
                                Expanded(
                                    child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                      Text(
                                          isOpen
                                              ? 'Shift is OPEN'
                                              : 'No active shift',
                                          style: TextStyle(
                                              fontWeight: FontWeight.w700,
                                              color: isOpen
                                                  ? AppTheme.accent
                                                  : AppTheme.text2)),
                                      if (isOpen)
                                        Text(
                                            'Opening: ₹${fmt.format(_num(_current['opening_cash']))}',
                                            style: TextStyle(
                                                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38),
                                                fontSize: 12))
                                    ]))
                              ])),
                        if (_shift.isEmpty)
                          const EmptyState(
                              message: 'No shift data for this date',
                              icon: Icons.schedule)
                        else
                          GridView.count(
                              crossAxisCount: 2,
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              crossAxisSpacing: 12,
                              mainAxisSpacing: 12,
                              childAspectRatio: 1.5,
                              children: [
                                StatCard(
                                    label: 'Orders',
                                    value: '${_shift['total_orders'] ?? 0}',
                                    icon: Icons.receipt_long,
                                    color: AppTheme.blue),
                                StatCard(
                                    label: 'Revenue',
                                    value:
                                        '₹${fmt.format(_num(_shift['total_revenue']))}',
                                    icon: Icons.currency_rupee,
                                    color: AppTheme.primary),
                                StatCard(
                                    label: 'Opening Cash',
                                    value:
                                        '₹${fmt.format(_num(_shift['opening_cash']))}',
                                    icon: Icons.money,
                                    color: AppTheme.accent),
                                StatCard(
                                    label: 'Closing Cash',
                                    value:
                                        '₹${fmt.format(_num(_shift['closing_cash']))}',
                                    icon: Icons.money_off,
                                    color: AppTheme.yellow),
                              ]),
                      ]))),
    ]);
  }
}

// CONSOLIDATED
class _ConsolidatedReport extends StatefulWidget {
  const _ConsolidatedReport();
  @override
  State<_ConsolidatedReport> createState() => _ConsolidatedReportState();
}

class _ConsolidatedReportState extends State<_ConsolidatedReport> {
  final _api = ApiService.instance;
  Map<String, dynamic> _data = {};
  List<dynamic> _branches = [];
  bool _loading = false;
  String _from = _defaultFrom(), _to = _defaultToday();
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await _api.getConsolidatedReport(from: _from, to: _to);
      final d = asMap(res);
      _data = Map<String, dynamic>.from(d['totals'] ?? d['summary'] ?? {});
      _branches = d['branches'] ?? [];
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('$e'), backgroundColor: AppTheme.red));
    }
    setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final fmt = NumberFormat('#,##0.00', 'en_IN');
    return Column(children: [
      _dateFilterBar(
          context, _from, _to, (v) => _from = v, (v) => _to = v, _load),
      Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (_data.isNotEmpty) ...[
                          GridView.count(
                              crossAxisCount: 2,
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              crossAxisSpacing: 12,
                              mainAxisSpacing: 12,
                              childAspectRatio: 1.5,
                              children: [
                                StatCard(
                                    label: 'Total Revenue',
                                    value:
                                        '₹${fmt.format(_num(_data['total_revenue']))}',
                                    icon: Icons.currency_rupee,
                                    color: AppTheme.primary),
                                StatCard(
                                    label: 'Total Orders',
                                    value: '${_data['total_orders'] ?? 0}',
                                    icon: Icons.receipt_long,
                                    color: AppTheme.blue),
                                StatCard(
                                    label: 'Total Tax',
                                    value:
                                        '₹${fmt.format(_num(_data['total_tax']))}',
                                    icon: Icons.percent,
                                    color: AppTheme.yellow),
                                StatCard(
                                    label: 'Net Revenue',
                                    value:
                                        '₹${fmt.format(_num(_data['net_revenue']))}',
                                    icon: Icons.trending_up,
                                    color: AppTheme.accent),
                              ]),
                          const SizedBox(height: 20),
                        ],
                        if (_branches.isNotEmpty) ...[
                          const Text('By Branch',
                              style: TextStyle(
                                  fontSize: 15, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 10),
                          ..._branches.map((b) {
                            final branch = b as Map;
                            return Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                    color: Theme.of(context).colorScheme.surface,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: Theme.of(context).dividerColor)),
                                child: Row(children: [
                                  Expanded(
                                      child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                        Text(branch['name']?.toString() ?? '',
                                            style: const TextStyle(
                                                fontWeight: FontWeight.w700)),
                                        Text('${branch['orders'] ?? 0} orders',
                                            style: TextStyle(
                                                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38),
                                                fontSize: 12))
                                      ])),
                                  Text(
                                      '₹${fmt.format(_num(branch['revenue']))}',
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          color: AppTheme.primary))
                                ]));
                          }),
                        ],
                        if (_data.isEmpty && _branches.isEmpty)
                          const EmptyState(
                              message: 'No data for this period',
                              icon: Icons.bar_chart_outlined),
                      ]))),
    ]);
  }
}
