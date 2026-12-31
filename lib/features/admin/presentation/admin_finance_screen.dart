import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/network/api_response.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../core/widgets/file_helpers.dart';
import '../../staff/domain/staff_models.dart';
import '../data/admin_repository.dart';
import 'admin_operations_screen.dart';
import 'admin_recurring_invoices_screen.dart';
import '../domain/admin_models.dart';

final adminInvoicesProvider = FutureProvider<List<InvoiceModel>>((ref) {
  return ref.watch(adminRepositoryProvider).getInvoices();
});

final adminInvoiceDetailProvider =
    FutureProvider.family<InvoiceModel, int>((ref, id) {
  return ref.watch(adminRepositoryProvider).getInvoice(id);
});

final adminExpensesProvider =
    FutureProvider.family<List<ExpenseModel>, bool>((ref, pendingOnly) {
  return ref.watch(adminRepositoryProvider).getExpenses(pendingOnly: pendingOnly);
});

class AdminFinanceScreen extends ConsumerWidget {
  const AdminFinanceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          toolbarHeight: 0,
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Invoices'),
              Tab(text: 'Expenses'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            _AdminInvoicesTab(),
            _AdminExpensesTab(),
          ],
        ),
      ),
    );
  }
}

class _AdminInvoicesTab extends ConsumerStatefulWidget {
  const _AdminInvoicesTab();

  @override
  ConsumerState<_AdminInvoicesTab> createState() => _AdminInvoicesTabState();
}

class _AdminInvoicesTabState extends ConsumerState<_AdminInvoicesTab> {
  final _searchCtrl = TextEditingController();
  String _query = '';
  String _statusFilter = 'all';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final asyncInvoices = ref.watch(adminInvoicesProvider);
    const statuses = [
      ('all', 'All'),
      ('draft', 'Draft'),
      ('sent', 'Sent'),
      ('partial', 'Partial'),
      ('paid', 'Paid'),
      ('overdue', 'Overdue'),
    ];

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'admin_finance_fab',
        onPressed: () => _openCreateInvoice(context, ref),
        icon: const Icon(Icons.receipt),
        label: const Text('New Invoice'),
      ),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(adminInvoicesProvider),
        child: asyncInvoices.when(
          loading: () => const LoadingView(),
          error: (e, _) => ErrorStateView(
            error: e,
            onRetry: () => ref.invalidate(adminInvoicesProvider),
          ),
          data: (invoices) {
            final filtered = invoices.where((inv) {
              if (_statusFilter != 'all' &&
                  inv.status.toLowerCase() != _statusFilter) {
                return false;
              }
              if (_query.isNotEmpty) {
                final q = _query.toLowerCase();
                final matchNum = inv.invoiceNumber.toLowerCase().contains(q);
                final matchClient =
                    (inv.customerName ?? '').toLowerCase().contains(q);
                if (!matchNum && !matchClient) return false;
              }
              return true;
            }).toList();

            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  child: Row(
                    children: [
                      ActionChip(
                        avatar: const Icon(Icons.repeat_outlined, size: 16),
                        label: const Text('Recurring Invoices'),
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                const AdminRecurringInvoicesScreen(),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: (v) => setState(() => _query = v.trim()),
                    decoration: const InputDecoration(
                      hintText: 'Search invoices by number or client...',
                      prefixIcon: Icon(Icons.search, size: 18),
                      isDense: true,
                    ),
                  ),
                ),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(16, 2, 16, 6),
                  child: Row(
                    children: statuses.map((s) {
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(s.$2),
                          selected: _statusFilter == s.$1,
                          onSelected: (_) =>
                              setState(() => _statusFilter = s.$1),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                Expanded(
                  child: filtered.isEmpty
                      ? const EmptyStateView(
                          title: 'No matching invoices',
                          icon: Icons.request_quote_outlined,
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                          itemCount: filtered.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, idx) {
                final inv = filtered[idx];
                return Card(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => context.push('/admin/invoices/${inv.id}'),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  inv.invoiceNumber,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  [
                                    inv.customerName ?? 'Client',
                                    if (inv.dueDate != null)
                                      'Due ${formatDisplayDate(inv.dueDate)}',
                                  ].join(' • '),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                formatCurrency(inv.totalAmount),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 6),
                              StatusBadge(status: inv.status),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _openCreateInvoice(BuildContext context, WidgetRef ref) async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => const AdminCreateInvoiceScreen(),
      ),
    );
    if (created == true) ref.invalidate(adminInvoicesProvider);
  }
}

class _InvoiceDraftItem {
  _InvoiceDraftItem({
    this.serviceId,
    this.serviceName = 'No service package',
    String qty = '1',
    String price = '',
    String description = '',
  })  : qtyCtrl = TextEditingController(text: qty),
        priceCtrl = TextEditingController(text: price),
        descCtrl = TextEditingController(text: description);

  int? serviceId;
  String serviceName;
  final TextEditingController qtyCtrl;
  final TextEditingController priceCtrl;
  final TextEditingController descCtrl;

  double get qty => double.tryParse(qtyCtrl.text.trim()) ?? 0;
  double get price => double.tryParse(priceCtrl.text.trim()) ?? 0;
  double get lineTotal => (qty * price).clamp(0, double.infinity);

  void dispose() {
    qtyCtrl.dispose();
    priceCtrl.dispose();
    descCtrl.dispose();
  }
}

class AdminCreateInvoiceScreen extends ConsumerStatefulWidget {
  const AdminCreateInvoiceScreen({super.key});

  @override
  ConsumerState<AdminCreateInvoiceScreen> createState() =>
      _AdminCreateInvoiceScreenState();
}

class _AdminCreateInvoiceScreenState
    extends ConsumerState<AdminCreateInvoiceScreen> {
  int? _customerId;
  String _customerName = 'Select customer';
  int? _projectId;
  String _projectName = 'No project linked';
  final _brandCtrl = TextEditingController();
  DateTime _issueDate = DateTime.now();
  DateTime _dueDate = DateTime.now().add(const Duration(days: 30));
  final _termsCtrl = TextEditingController(text: 'Net 30');
  String _status = 'draft';
  final _notesCtrl = TextEditingController();
  bool _isRecurring = false;
  String _recurringFrequency = 'monthly';
  final List<_InvoiceDraftItem> _items = [_InvoiceDraftItem(qty: '1', price: '')];
  final _taxCtrl = TextEditingController();
  final _discountCtrl = TextEditingController();

  List<CustomerModel> _customers = const [];
  bool _loadingCustomers = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadCustomers();
  }

  @override
  void dispose() {
    _brandCtrl.dispose();
    _termsCtrl.dispose();
    _notesCtrl.dispose();
    _taxCtrl.dispose();
    _discountCtrl.dispose();
    for (final item in _items) {
      item.dispose();
    }
    super.dispose();
  }

  Future<void> _loadCustomers() async {
    try {
      final list = await ref.read(adminRepositoryProvider).getCustomers();
      if (!mounted) return;
      setState(() {
        _customers = list;
        _loadingCustomers = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingCustomers = false;
        _error = 'Failed to load customers: $e';
      });
    }
  }

  double get _subtotal =>
      _items.fold<double>(0, (sum, item) => sum + item.lineTotal);
  double get _tax => double.tryParse(_taxCtrl.text.trim()) ?? 0;
  double get _discount => double.tryParse(_discountCtrl.text.trim()) ?? 0;
  double get _total => (_subtotal + _tax - _discount).clamp(0, double.infinity);

  String _fmtDate(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> _pickCustomer() async {
    if (_customers.isEmpty) return;
    final searchCtrl = TextEditingController();
    final picked = await showModalBottomSheet<CustomerModel>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (mCtx) => StatefulBuilder(
        builder: (mCtx, setPickState) {
          final q = searchCtrl.text.trim().toLowerCase();
          final filtered = q.isEmpty
              ? _customers
              : _customers
                  .where(
                    (c) =>
                        c.name.toLowerCase().contains(q) ||
                        (c.companyName ?? '').toLowerCase().contains(q) ||
                        (c.email ?? '').toLowerCase().contains(q),
                  )
                  .toList();
          return SizedBox(
            height: MediaQuery.of(mCtx).size.height * 0.55,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: TextField(
                    controller: searchCtrl,
                    onChanged: (_) => setPickState(() {}),
                    decoration: const InputDecoration(
                      hintText: 'Search customer...',
                      prefixIcon: Icon(Icons.search, size: 18),
                      isDense: true,
                    ),
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    itemCount: filtered.length,
                    itemBuilder: (_, idx) {
                      final c = filtered[idx];
                      final title = c.companyName?.isNotEmpty == true
                          ? c.companyName!
                          : c.name;
                      return ListTile(
                        title: Text(title),
                        subtitle: c.email != null ? Text(c.email!) : null,
                        trailing: c.id == _customerId
                            ? const Icon(Icons.check, color: AppColors.primary)
                            : null,
                        onTap: () => Navigator.pop(mCtx, c),
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
    if (picked != null && mounted) {
      setState(() {
        _customerId = picked.id;
        _customerName = picked.companyName?.isNotEmpty == true
            ? picked.companyName!
            : picked.name;
        if (_brandCtrl.text.trim().isEmpty &&
            picked.companyName?.isNotEmpty == true) {
          _brandCtrl.text = picked.companyName!;
        }
      });
    }
  }

  Future<void> _pickProject() async {
    final searchCtrl = TextEditingController();
    final picked = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (mCtx) => Consumer(
        builder: (mCtx, modalRef, _) => StatefulBuilder(
          builder: (mCtx, setPickState) {
            final asyncProjects = modalRef.watch(adminProjectsProvider);
            final projects = asyncProjects.asData?.value ?? const [];
            final q = searchCtrl.text.trim().toLowerCase();
            final filtered = q.isEmpty
                ? projects
                : projects
                    .where(
                      (p) =>
                          p.name.toLowerCase().contains(q) ||
                          (p.customerName ?? '').toLowerCase().contains(q),
                    )
                    .toList();
            return SizedBox(
              height: MediaQuery.of(mCtx).size.height * 0.55,
              child: Column(
                children: [
                  if (asyncProjects.isLoading)
                    const LinearProgressIndicator(minHeight: 2),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: TextField(
                      controller: searchCtrl,
                      onChanged: (_) => setPickState(() {}),
                      decoration: const InputDecoration(
                        hintText: 'Search project...',
                        prefixIcon: Icon(Icons.search, size: 18),
                        isDense: true,
                      ),
                    ),
                  ),
                  Expanded(
                    child: ListView(
                      children: [
                        ListTile(
                          leading: const Icon(Icons.folder_off_outlined, size: 18),
                          title: const Text('No project linked'),
                          trailing: _projectId == null
                              ? const Icon(Icons.check, color: AppColors.primary)
                              : null,
                          onTap: () => Navigator.pop(mCtx, -1),
                        ),
                        ...filtered.map(
                          (p) => ListTile(
                            leading: const Icon(Icons.folder_outlined, size: 18),
                            title: Text(p.name),
                            subtitle: (p.customerName ?? '').isNotEmpty
                                ? Text(
                                    p.customerName!,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.textMuted,
                                    ),
                                  )
                                : null,
                            trailing: _projectId == p.id
                                ? const Icon(
                                    Icons.check,
                                    color: AppColors.primary,
                                  )
                                : null,
                            onTap: () => Navigator.pop(mCtx, p.id),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
    if (picked == null || !mounted) return;
    final projects =
        ref.read(adminProjectsProvider).asData?.value ?? const [];
    setState(() {
      if (picked == -1) {
        _projectId = null;
        _projectName = 'No project linked';
      } else {
        _projectId = picked;
        _projectName = projects.firstWhere((p) => p.id == picked).name;
      }
    });
  }

  Future<void> _pickStatus() async {
    const statuses = [
      ('draft', 'Draft'),
      ('sent', 'Sent'),
      ('paid', 'Paid'),
      ('overdue', 'Overdue'),
    ];
    final picked = await showModalBottomSheet<String>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (mCtx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: statuses
              .map(
                (s) => ListTile(
                  title: Text(s.$2),
                  trailing: _status == s.$1
                      ? const Icon(Icons.check, color: AppColors.primary)
                      : null,
                  onTap: () => Navigator.pop(mCtx, s.$1),
                ),
              )
              .toList(),
        ),
      ),
    );
    if (picked != null && mounted) {
      setState(() => _status = picked);
    }
  }

  double _servicePrice(LookupOption s) {
    const keys = [
      'default_price',
      'base_price',
      'price',
      'unit_price',
      'amount',
      'rate',
      'cost',
      'fee',
      'package_price',
      'selling_price',
      'monthly_price',
      'yearly_price',
    ];
    dynamic raw;
    for (final k in keys) {
      if (s.extra[k] != null && s.extra[k].toString().trim().isNotEmpty) {
        raw = s.extra[k];
        break;
      }
    }
    if (raw == null) {
      for (final entry in s.extra.entries) {
        final key = entry.key.toLowerCase();
        if ((key.contains('price') ||
                key.contains('amount') ||
                key.contains('rate')) &&
            entry.value != null &&
            entry.value.toString().trim().isNotEmpty) {
          raw = entry.value;
          break;
        }
      }
    }
    if (raw == null) return 0;
    if (raw is num) return raw.toDouble();
    final cleaned = raw.toString().replaceAll(RegExp(r'[^0-9.\-]'), '');
    return double.tryParse(cleaned) ?? 0;
  }

  Future<void> _pickService(_InvoiceDraftItem item) async {
    final searchCtrl = TextEditingController();
    String formatCycle(String? raw) {
      final v = (raw ?? '').trim().toLowerCase().replaceAll('_', ' ');
      if (v.isEmpty) return '';
      return v
          .split(' ')
          .where((w) => w.isNotEmpty)
          .map((w) => w[0].toUpperCase() + w.substring(1))
          .join(' ');
    }

    final picked = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (mCtx) => Consumer(
        builder: (mCtx, modalRef, _) => StatefulBuilder(
          builder: (mCtx, setPickState) {
            final asyncServices = modalRef.watch(adminServicePackagesProvider);
            final services = asyncServices.asData?.value ?? const [];
            final q = searchCtrl.text.trim().toLowerCase();
            final filtered = q.isEmpty
                ? services
                : services
                    .where((s) => s.name.toLowerCase().contains(q))
                    .toList();
            return SizedBox(
              height: MediaQuery.of(mCtx).size.height * 0.58,
              child: Column(
                children: [
                  if (asyncServices.isLoading)
                    const LinearProgressIndicator(minHeight: 2),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                    child: TextField(
                      controller: searchCtrl,
                      onChanged: (_) => setPickState(() {}),
                      decoration: const InputDecoration(
                        hintText: 'Search service packages...',
                        prefixIcon: Icon(Icons.search, size: 18),
                        isDense: true,
                      ),
                    ),
                  ),
                  Expanded(
                    child: ListView(
                      children: [
                        ListTile(
                          title: const Text(
                            'No service package',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                          trailing: item.serviceId == null
                              ? const Icon(
                                  Icons.check,
                                  color: AppColors.primary,
                                )
                              : null,
                          onTap: () => Navigator.pop(mCtx, -1),
                        ),
                        ...filtered.map((s) {
                          final price = _servicePrice(s);
                          final cycle = formatCycle(
                            asNullableString(
                              s.extra['billing_cycle'] ??
                                  s.extra['frequency'] ??
                                  s.extra['cycle'] ??
                                  s.extra['type'],
                            ),
                          );
                          final subParts = <String>[
                            if (cycle.isNotEmpty) cycle,
                            if (price > 0) formatCurrency(price),
                          ];
                          return ListTile(
                            title: Text(s.name),
                            subtitle: subParts.isNotEmpty
                                ? Text(
                                    subParts.join(' — '),
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.textMuted,
                                    ),
                                  )
                                : null,
                            trailing: item.serviceId == s.id
                                ? const Icon(
                                    Icons.check,
                                    color: AppColors.primary,
                                  )
                                : null,
                            onTap: () => Navigator.pop(mCtx, s.id),
                          );
                        }),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
    if (picked == null || !mounted) return;
    final services =
        ref.read(adminServicePackagesProvider).asData?.value ?? const [];
    setState(() {
      if (picked == -1) {
        item.serviceId = null;
        item.serviceName = 'No service package';
      } else {
        final s = services.firstWhere((e) => e.id == picked);
        item.serviceId = s.id;
        item.serviceName = s.name;
        final price = _servicePrice(s);
        if (price > 0) {
          item.priceCtrl.text = price.toStringAsFixed(0);
        }
        if (item.descCtrl.text.trim().isEmpty) {
          item.descCtrl.text =
              asNullableString(s.extra['description']) ?? s.name;
        }
      }
    });
  }

  Future<void> _submit() async {
    if (_customerId == null) {
      setState(() => _error = 'Create a customer first before issuing an invoice.');
      return;
    }
    for (var i = 0; i < _items.length; i++) {
      final item = _items[i];
      if (item.qty <= 0) {
        setState(() => _error = 'Item ${i + 1}: Quantity must be greater than 0.');
        return;
      }
      if (item.descCtrl.text.trim().isEmpty) {
        setState(() => _error = 'Item ${i + 1}: Description is required.');
        return;
      }
    }
    if (_total <= 0) {
      setState(() => _error = 'Total amount must be greater than 0.');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(adminRepositoryProvider).createInvoice(
            customerId: _customerId!,
            projectId: _projectId,
            customerBrand: _brandCtrl.text.trim(),
            total: _total,
            subtotal: _subtotal,
            taxAmount: _tax,
            discountAmount: _discount,
            issueDate: _fmtDate(_issueDate),
            dueDate: _fmtDate(_dueDate),
            paymentTerms: _termsCtrl.text.trim(),
            status: _status,
            notes: _notesCtrl.text.trim(),
            isRecurring: _isRecurring,
            recurringFrequency: _isRecurring ? _recurringFrequency : null,
            items: _items
                .map(
                  (it) => {
                    if (it.serviceId != null) 'service_id': it.serviceId,
                    'description': it.descCtrl.text.trim(),
                    'quantity': it.qty,
                    'unit_price': it.price,
                    'total': it.lineTotal,
                  },
                )
                .toList(),
          );
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.detailedMessage);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Create invoice')),
      bottomNavigationBar: _loadingCustomers
          ? null
          : StickyFormBottomBar(
              submitLabel: 'Create invoice',
              loading: _saving,
              onSubmit: _submit,
            ),
      body: _loadingCustomers
          ? const LoadingView()
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                FormErrorBanner(message: _error),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        InkWell(
                          onTap: _pickCustomer,
                          child: InputDecorator(
                            decoration: const InputDecoration(
                              labelText: 'Customer *',
                              prefixIcon: Icon(Icons.person_outline, size: 18),
                              suffixIcon: Icon(Icons.keyboard_arrow_down),
                            ),
                            child: Text(
                              _customerName,
                              style: TextStyle(
                                color: _customerId == null
                                    ? AppColors.textMuted
                                    : AppColors.textPrimary,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        InkWell(
                          onTap: _pickProject,
                          child: InputDecorator(
                            decoration: const InputDecoration(
                              labelText: 'Project (optional)',
                              helperText: 'Link this invoice to a client project.',
                              prefixIcon: Icon(Icons.folder_outlined, size: 18),
                              suffixIcon: Icon(Icons.keyboard_arrow_down),
                            ),
                            child: Text(
                              _projectName,
                              style: TextStyle(
                                color: _projectId == null
                                    ? AppColors.textMuted
                                    : AppColors.textPrimary,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _brandCtrl,
                          decoration: InputDecoration(
                            labelText: 'Customer brand / trade name',
                            hintText: 'e.g. Nova Retail',
                            hintStyle: TextStyle(
                              color: AppColors.textMuted.withValues(alpha: 0.55),
                            ),
                            floatingLabelBehavior: FloatingLabelBehavior.always,
                            helperText:
                                'Brand printed on the invoice. Suggestions come from the customer.',
                            helperMaxLines: 2,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: InkWell(
                                onTap: () async {
                                  final d = await showDatePicker(
                                    context: context,
                                    initialDate: _issueDate,
                                    firstDate: DateTime(2020),
                                    lastDate: DateTime(2035),
                                  );
                                  if (d != null) setState(() => _issueDate = d);
                                },
                                child: InputDecorator(
                                  decoration: const InputDecoration(
                                    labelText: 'Invoice date *',
                                    suffixIcon: Icon(
                                      Icons.calendar_today_outlined,
                                      size: 16,
                                    ),
                                  ),
                                  child: Text(_fmtDate(_issueDate)),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: InkWell(
                                onTap: () async {
                                  final d = await showDatePicker(
                                    context: context,
                                    initialDate: _dueDate,
                                    firstDate: DateTime(2020),
                                    lastDate: DateTime(2035),
                                  );
                                  if (d != null) setState(() => _dueDate = d);
                                },
                                child: InputDecorator(
                                  decoration: const InputDecoration(
                                    labelText: 'Due date *',
                                    suffixIcon: Icon(
                                      Icons.calendar_today_outlined,
                                      size: 16,
                                    ),
                                  ),
                                  child: Text(_fmtDate(_dueDate)),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _termsCtrl,
                                decoration: InputDecoration(
                                  labelText: 'Payment terms',
                                  hintText: 'Net 30',
                                  hintStyle: TextStyle(
                                    color: AppColors.textMuted
                                        .withValues(alpha: 0.55),
                                  ),
                                  floatingLabelBehavior:
                                      FloatingLabelBehavior.always,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: InkWell(
                                onTap: _pickStatus,
                                child: InputDecorator(
                                  decoration: const InputDecoration(
                                    labelText: 'Status',
                                    suffixIcon: Icon(Icons.keyboard_arrow_down),
                                  ),
                                  child: Text(
                                    _status[0].toUpperCase() +
                                        _status.substring(1),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _notesCtrl,
                          maxLines: 3,
                          decoration: InputDecoration(
                            labelText: 'Notes',
                            hintText:
                                'Additional notes or payment instructions...',
                            hintStyle: TextStyle(
                              color: AppColors.textMuted.withValues(alpha: 0.55),
                            ),
                            floatingLabelBehavior: FloatingLabelBehavior.always,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Card(
                  child: CheckboxListTile(
                    value: _isRecurring,
                    onChanged: (v) => setState(() => _isRecurring = v ?? false),
                    controlAffinity: ListTileControlAffinity.leading,
                    title: const Text(
                      'Create as recurring invoice',
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                    ),
                    subtitle: const Text(
                      'Also save this invoice as a recurring template that regenerates on schedule.',
                      style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                    ),
                  ),
                ),
                if (_isRecurring) ...[
                  const SizedBox(height: 8),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: AppPickerField<String>(
                        value: _recurringFrequency,
                        labelText: 'Recurring Frequency',
                        options: const [
                          AppPickerOption(value: 'weekly', label: 'Weekly'),
                          AppPickerOption(value: 'monthly', label: 'Monthly'),
                          AppPickerOption(
                            value: 'quarterly',
                            label: 'Quarterly',
                          ),
                          AppPickerOption(value: 'yearly', label: 'Yearly'),
                        ],
                        onSelected: (v) =>
                            setState(() => _recurringFrequency = v),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Invoice items',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            OutlinedButton.icon(
                              onPressed: () => setState(
                                () => _items.add(_InvoiceDraftItem()),
                              ),
                              icon: const Icon(Icons.add, size: 16),
                              label: const Text('Add item'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        ...List.generate(_items.length, (idx) {
                          final item = _items[idx];
                          return Container(
                            margin: EdgeInsets.only(
                              bottom: idx == _items.length - 1 ? 0 : 12,
                            ),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              border: Border.all(color: AppColors.border),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                InkWell(
                                  onTap: () => _pickService(item),
                                  child: InputDecorator(
                                    decoration: const InputDecoration(
                                      labelText: 'Service (optional)',
                                      suffixIcon:
                                          Icon(Icons.keyboard_arrow_down),
                                    ),
                                    child: Text(item.serviceName),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    Expanded(
                                      child: TextField(
                                        controller: item.qtyCtrl,
                                        keyboardType:
                                            const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                        onChanged: (_) => setState(() {}),
                                        decoration: const InputDecoration(
                                          labelText: 'Quantity *',
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: TextField(
                                        controller: item.priceCtrl,
                                        keyboardType:
                                            const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                        onChanged: (_) => setState(() {}),
                                        decoration: InputDecoration(
                                          labelText: 'Unit price *',
                                          hintText: '0',
                                          hintStyle: TextStyle(
                                            color: AppColors.textMuted
                                                .withValues(alpha: 0.55),
                                          ),
                                          floatingLabelBehavior:
                                              FloatingLabelBehavior.always,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    Expanded(
                                      child: InputDecorator(
                                        decoration: const InputDecoration(
                                          labelText: 'Line total',
                                        ),
                                        child: Text(
                                          formatCurrency(item.lineTotal),
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    OutlinedButton(
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: AppColors.danger,
                                        side: BorderSide(
                                          color: AppColors.danger.withValues(
                                            alpha: 0.4,
                                          ),
                                        ),
                                        minimumSize: const Size(88, 48),
                                      ),
                                      onPressed: _items.length > 1
                                          ? () {
                                              setState(() {
                                                _items.removeAt(idx).dispose();
                                              });
                                            }
                                          : null,
                                      child: const Text('Remove'),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                TextField(
                                  controller: item.descCtrl,
                                  decoration: const InputDecoration(
                                    labelText: 'Description *',
                                    hintText: 'Item details...',
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        InputDecorator(
                          decoration: const InputDecoration(
                            labelText: 'Subtotal',
                          ),
                          child: Text(
                            formatCurrency(_subtotal),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _taxCtrl,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                  decimal: true,
                                ),
                                onChanged: (_) => setState(() {}),
                                decoration: InputDecoration(
                                  labelText: 'Tax amount (₹)',
                                  hintText: '0',
                                  hintStyle: TextStyle(
                                    color: AppColors.textMuted
                                        .withValues(alpha: 0.55),
                                  ),
                                  floatingLabelBehavior:
                                      FloatingLabelBehavior.always,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextField(
                                controller: _discountCtrl,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                  decimal: true,
                                ),
                                onChanged: (_) => setState(() {}),
                                decoration: InputDecoration(
                                  labelText: 'Discount amount (₹)',
                                  hintText: '0',
                                  hintStyle: TextStyle(
                                    color: AppColors.textMuted
                                        .withValues(alpha: 0.55),
                                  ),
                                  floatingLabelBehavior:
                                      FloatingLabelBehavior.always,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: AppColors.primary.withValues(alpha: 0.25),
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Total amount',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                formatCurrency(_total),
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.primary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),
              ],
            ),
    );
  }
}

class _AdminExpensesTab extends ConsumerStatefulWidget {
  const _AdminExpensesTab();

  @override
  ConsumerState<_AdminExpensesTab> createState() => _AdminExpensesTabState();
}

class _AdminExpensesTabState extends ConsumerState<_AdminExpensesTab> {
  bool _pendingOnly = true;

  @override
  Widget build(BuildContext context) {
    final asyncExpenses = ref.watch(adminExpensesProvider(_pendingOnly));

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Row(
            children: [
              ChoiceChip(
                label: const Text('Pending Approval'),
                selected: _pendingOnly,
                onSelected: (_) => setState(() => _pendingOnly = true),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: const Text('All Expenses'),
                selected: !_pendingOnly,
                onSelected: (_) => setState(() => _pendingOnly = false),
              ),
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () async =>
                ref.invalidate(adminExpensesProvider(_pendingOnly)),
            child: asyncExpenses.when(
              loading: () => const LoadingView(),
              error: (e, _) => ErrorStateView(
                error: e,
                onRetry: () =>
                    ref.invalidate(adminExpensesProvider(_pendingOnly)),
              ),
              data: (expenses) {
                if (expenses.isEmpty) {
                  return const EmptyStateView(
                    title: 'No expenses found',
                    icon: Icons.receipt_long_outlined,
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: expenses.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, idx) {
                    final e = expenses[idx];
                    final isPending = e.status.toLowerCase() == 'pending';
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    e.title,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                StatusBadge(status: e.status),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${e.staffName ?? 'Staff'} • ${formatCurrency(e.amount)} • ${formatDisplayDate(e.expenseDate)}',
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 13,
                              ),
                            ),
                            if (isPending) ...[
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton(
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: AppColors.danger,
                                      ),
                                      onPressed: () async {
                                        await ref
                                            .read(adminRepositoryProvider)
                                            .decideExpense(
                                              e.id,
                                              decision: 'rejected',
                                            );
                                        ref.invalidate(adminExpensesProvider);
                                      },
                                      child: const Text('Reject'),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: FilledButton(
                                      style: FilledButton.styleFrom(
                                        minimumSize: const Size(0, 42),
                                      ),
                                      onPressed: () async {
                                        await ref
                                            .read(adminRepositoryProvider)
                                            .decideExpense(
                                              e.id,
                                              decision: 'approved',
                                            );
                                        ref.invalidate(adminExpensesProvider);
                                      },
                                      child: const Text('Approve'),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

class AdminInvoiceDetailScreen extends ConsumerWidget {
  const AdminInvoiceDetailScreen({super.key, required this.invoiceId});

  final int invoiceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncInvoice = ref.watch(adminInvoiceDetailProvider(invoiceId));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Invoice Detail'),
        actions: [
          IconButton(
            tooltip: 'Send on WhatsApp',
            icon: const Icon(Icons.chat_outlined),
            onPressed: () =>
                showSendInvoiceWhatsappSheet(context, ref, invoiceId),
          ),
          IconButton(
            tooltip: 'Share PDF',
            icon: const Icon(Icons.picture_as_pdf_outlined),
            onPressed: () => FileHelpers.downloadAndShare(
              context,
              apiClient: ref.read(apiClientProvider),
              endpoint: ApiEndpoints.adminInvoicePdf(invoiceId),
              fileName: 'invoice_$invoiceId.pdf',
            ),
          ),
        ],
      ),
      body: asyncInvoice.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorStateView(
          error: e,
          onRetry: () => ref.invalidate(adminInvoiceDetailProvider(invoiceId)),
        ),
        data: (inv) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            inv.invoiceNumber,
                            style: Theme.of(context)
                                .textTheme
                                .titleLarge
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                        ),
                        StatusBadge(status: inv.status),
                      ],
                    ),
                    const SizedBox(height: 10),
                    InfoRow(
                      label: 'Customer',
                      value: inv.customerName ?? '—',
                    ),
                    InfoRow(
                      label: 'Total',
                      value: formatCurrency(inv.totalAmount),
                    ),
                    InfoRow(
                      label: 'Paid',
                      value: formatCurrency(inv.paidAmount),
                    ),
                    InfoRow(
                      label: 'Due',
                      value: formatCurrency(inv.dueAmount),
                    ),
                    InfoRow(
                      label: 'Due Date',
                      value: formatDisplayDate(inv.dueDate),
                    ),
                    const SizedBox(height: 14),
                    if (inv.status.toLowerCase() != 'cancelled')
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          if (inv.status.toLowerCase() != 'paid')
                            FilledButton.icon(
                              style: FilledButton.styleFrom(
                                minimumSize: const Size(0, 42),
                              ),
                              onPressed: () async {
                                try {
                                  await ref
                                      .read(adminRepositoryProvider)
                                      .sendInvoice(invoiceId);
                                  ref.invalidate(
                                    adminInvoiceDetailProvider(invoiceId),
                                  );
                                  ref.invalidate(adminInvoicesProvider);
                                  if (context.mounted) {
                                    showAppSnackBar(context, 'Invoice sent.');
                                  }
                                } on ApiException catch (e) {
                                  if (context.mounted) {
                                    showAppSnackBar(
                                      context,
                                      e.detailedMessage,
                                      isError: true,
                                    );
                                  }
                                } catch (e) {
                                  if (context.mounted) {
                                    showAppSnackBar(
                                      context,
                                      e.toString(),
                                      isError: true,
                                    );
                                  }
                                }
                              },
                              icon: const Icon(Icons.send, size: 18),
                              label: const Text('Send'),
                            ),
                          if (inv.dueAmount > 0 &&
                              inv.status.toLowerCase() != 'paid')
                            OutlinedButton.icon(
                              onPressed: () =>
                                  _recordPayment(context, ref, inv.dueAmount),
                              icon:
                                  const Icon(Icons.payments_outlined, size: 18),
                              label: const Text('Record Payment'),
                            ),
                          if (inv.status.toLowerCase() != 'paid')
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.danger,
                              ),
                              onPressed: () async {
                                final ok = await showConfirmDialog(
                                  context,
                                  title: 'Cancel Invoice',
                                  message: 'Cancel ${inv.invoiceNumber}?',
                                  cancelLabel: 'Back',
                                  confirmLabel: 'Yes, Cancel',
                                  destructive: true,
                                );
                                if (!ok) return;
                                try {
                                  await ref
                                      .read(adminRepositoryProvider)
                                      .cancelInvoice(invoiceId);
                                  ref.invalidate(
                                    adminInvoiceDetailProvider(invoiceId),
                                  );
                                  ref.invalidate(adminInvoicesProvider);
                                  if (context.mounted) {
                                    showAppSnackBar(
                                      context,
                                      'Invoice cancelled.',
                                    );
                                  }
                                } on ApiException catch (e) {
                                  if (context.mounted) {
                                    showAppSnackBar(
                                      context,
                                      e.detailedMessage,
                                      isError: true,
                                    );
                                  }
                                } catch (e) {
                                  if (context.mounted) {
                                    showAppSnackBar(
                                      context,
                                      e.toString(),
                                      isError: true,
                                    );
                                  }
                                }
                              },
                              icon: const Icon(Icons.cancel_outlined, size: 18),
                              label: const Text('Cancel'),
                            ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            const SectionHeader(title: 'Payment History'),
            const SizedBox(height: 8),
            if (inv.payments.isEmpty)
              const Text(
                'No payments recorded yet.',
                style: TextStyle(color: AppColors.textMuted),
              )
            else
              ...inv.payments.map(
                (p) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Card(
                    child: ListTile(
                      title: Text(
                        formatCurrency(p.amount),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        '${p.method ?? 'Payment'} • ${formatDisplayDate(p.paymentDate)}',
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _recordPayment(
    BuildContext context,
    WidgetRef ref,
    double due,
  ) async {
    final amountCtrl = TextEditingController(
      text: due > 0 ? due.toStringAsFixed(2) : '',
    );
    final refCtrl = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Record Payment'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: amountCtrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Amount'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: refCtrl,
              decoration: const InputDecoration(labelText: 'Reference'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              final amt = double.tryParse(amountCtrl.text.trim()) ?? 0;
              if (amt <= 0) return;
              await ref.read(adminRepositoryProvider).recordInvoicePayment(
                    invoiceId,
                    amount: amt,
                    reference: refCtrl.text.trim(),
                  );
              if (ctx.mounted) Navigator.of(ctx).pop(true);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (saved == true) {
      ref.invalidate(adminInvoiceDetailProvider(invoiceId));
      ref.invalidate(adminInvoicesProvider);
    }
  }
}

