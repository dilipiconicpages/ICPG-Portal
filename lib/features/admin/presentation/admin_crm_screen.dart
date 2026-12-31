import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/config/env.dart';
import '../../../core/network/api_response.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../auth/presentation/auth_provider.dart';
import '../../staff/domain/staff_models.dart';
import '../data/admin_repository.dart';
import 'admin_customer_detail_screen.dart';
import 'admin_finance_screen.dart';
import 'admin_leads_extras_screen.dart';
import 'admin_recurring_invoices_screen.dart';
import '../domain/admin_models.dart';

final adminLeadsProvider = FutureProvider<List<LeadModel>>((ref) {
  return ref.watch(adminRepositoryProvider).getLeads();
});

final adminLeadDetailProvider =
    FutureProvider.family<LeadModel, int>((ref, id) {
  return ref.watch(adminRepositoryProvider).getLead(id);
});

final adminCustomersProvider = FutureProvider<List<CustomerModel>>((ref) {
  return ref.watch(adminRepositoryProvider).getCustomers();
});

class AdminCrmScreen extends ConsumerStatefulWidget {
  const AdminCrmScreen({super.key});

  @override
  ConsumerState<AdminCrmScreen> createState() => _AdminCrmScreenState();
}

class _AdminCrmScreenState extends ConsumerState<AdminCrmScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  String _leadsSubView = 'sheets';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final onLeads = _tabController.index == 0;
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 0,
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Leads'),
            Tab(text: 'Customers'),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'admin_crm_fab',
        onPressed: () {
          if (!onLeads) {
            _openCreateCustomer(context, ref);
          } else if (_leadsSubView == 'sheets') {
            _openNewLeadSheet(context, ref);
          } else {
            _openCreateLead(context, ref);
          }
        },
        icon: const Icon(Icons.add),
        label: Text(
          !onLeads
              ? 'New Customer'
              : (_leadsSubView == 'sheets' ? 'New Lead Sheet' : 'New Lead'),
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _AdminLeadsTab(
            onSubViewChanged: (v) {
              if (_leadsSubView != v) setState(() => _leadsSubView = v);
            },
          ),
          const _AdminCustomersTab(),
        ],
      ),
    );
  }

  Future<void> _openCreateLead(BuildContext context, WidgetRef ref) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const AdminEditLeadScreen(),
      ),
    );
  }

  Future<void> _openCreateCustomer(BuildContext context, WidgetRef ref) async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => const AdminAddCustomerScreen(),
      ),
    );
    if (created == true) {
      ref.invalidate(adminCustomersProvider);
      ref.invalidate(adminLookupsProvider);
    }
  }
}

class AdminAddCustomerScreen extends ConsumerStatefulWidget {
  const AdminAddCustomerScreen({super.key});

  @override
  ConsumerState<AdminAddCustomerScreen> createState() =>
      _AdminAddCustomerScreenState();
}

class _AdminAddCustomerScreenState
    extends ConsumerState<AdminAddCustomerScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _companyCtrl = TextEditingController();
  final _industryCtrl = TextEditingController();
  final _mrrCtrl = TextEditingController();
  final _brandsCtrl = TextEditingController();
  final _designatedCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _projectCtrl = TextEditingController();
  final _serviceSearchCtrl = TextEditingController();
  final _dealValueCtrl = TextEditingController();
  final _paymentBookedCtrl = TextEditingController();
  final Set<int> _selectedServiceIds = {};
  String _status = 'active';
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _companyCtrl.dispose();
    _industryCtrl.dispose();
    _mrrCtrl.dispose();
    _brandsCtrl.dispose();
    _designatedCtrl.dispose();
    _addressCtrl.dispose();
    _projectCtrl.dispose();
    _serviceSearchCtrl.dispose();
    _dealValueCtrl.dispose();
    _paymentBookedCtrl.dispose();
    super.dispose();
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
    ];
    dynamic raw;
    for (final k in keys) {
      if (s.extra[k] != null && s.extra[k].toString().trim().isNotEmpty) {
        raw = s.extra[k];
        break;
      }
    }
    if (raw == null) return 0;
    if (raw is num) return raw.toDouble();
    final cleaned = raw.toString().replaceAll(RegExp(r'[^0-9.\-]'), '');
    return double.tryParse(cleaned) ?? 0;
  }

  String _serviceCycle(LookupOption s) {
    final v = (s.extra['billing_cycle'] ??
            s.extra['frequency'] ??
            s.extra['cycle'] ??
            s.extra['type'] ??
            '')
        .toString()
        .trim()
        .toLowerCase()
        .replaceAll('_', ' ');
    if (v.isEmpty) return '';
    return v
        .split(' ')
        .where((w) => w.isNotEmpty)
        .map((w) => w[0].toUpperCase() + w.substring(1))
        .join(' ');
  }

  void _recomputeDealValue(List<LookupOption> services) {
    double sum = 0;
    for (final s in services) {
      if (_selectedServiceIds.contains(s.id)) {
        sum += _servicePrice(s);
      }
    }
    _dealValueCtrl.text = sum > 0 ? sum.toStringAsFixed(0) : '';
  }

  InputDecoration _dec(String label, String hint, {String? helper}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      hintStyle: TextStyle(color: AppColors.textMuted.withValues(alpha: 0.55)),
      floatingLabelBehavior: FloatingLabelBehavior.always,
      helperText: helper,
      helperMaxLines: 2,
    );
  }

  Future<void> _pickStatus() async {
    const items = [
      ('active', 'Active (Ongoing Business & Invoicing)'),
      ('inactive', 'Inactive'),
    ];
    final picked = await showModalBottomSheet<String>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (mCtx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: items
              .map(
                (it) => ListTile(
                  title: Text(it.$2),
                  trailing: _status == it.$1
                      ? const Icon(Icons.check, color: AppColors.primary)
                      : null,
                  onTap: () => Navigator.pop(mCtx, it.$1),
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

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final brands = _brandsCtrl.text
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
      final mrr = double.tryParse(_mrrCtrl.text.trim());
      final dealVal = double.tryParse(_dealValueCtrl.text.trim());
      final paidNow = double.tryParse(_paymentBookedCtrl.text.trim());
      await ref.read(adminRepositoryProvider).createCustomer(
            name: _nameCtrl.text.trim(),
            email: _emailCtrl.text.trim(),
            phone: _phoneCtrl.text.trim(),
            companyName: _companyCtrl.text.trim(),
            industry: _industryCtrl.text.trim(),
            mrr: mrr,
            brands: brands,
            designatedPerson: _designatedCtrl.text.trim(),
            status: _status,
            address: _addressCtrl.text.trim(),
            projectName: _projectCtrl.text.trim(),
            serviceIds: _selectedServiceIds.toList(),
            dealValue: dealVal,
            paymentBookedNow: paidNow,
          );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Add Customer')),
      bottomNavigationBar: StickyFormBottomBar(
        submitLabel: 'Create Customer',
        loading: _saving,
        onSubmit: _submit,
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            FormErrorBanner(message: _error),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextFormField(
                      controller: _nameCtrl,
                      decoration: _dec(
                        'Customer Name *',
                        'e.g. Acme Innovations Pvt Ltd',
                      ),
                      validator: (v) =>
                          (v == null || v.trim().isEmpty) ? 'Required' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _emailCtrl,
                      keyboardType: TextInputType.emailAddress,
                      decoration: _dec(
                        'Email Address *',
                        'billing@company.com',
                      ),
                      validator: (v) =>
                          (v == null || v.trim().isEmpty) ? 'Required' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _phoneCtrl,
                      keyboardType: TextInputType.phone,
                      decoration: _dec('Phone Number', '+91 98765 43210'),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _companyCtrl,
                      decoration: _dec(
                        'Company / Group',
                        'Parent company or group',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _industryCtrl,
                      decoration: _dec(
                        'Industry / Sector',
                        'e.g. Healthcare, Retail, SaaS',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _mrrCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: _dec(
                        'Monthly MRR (₹/month)',
                        'e.g. 25000',
                        helper: 'Monthly retainer amount, if applicable.',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _brandsCtrl,
                      decoration: _dec(
                        'Brands',
                        'Nike, Adidas, Puma',
                        helper: 'Comma separated — e.g. Nike, Adidas, Puma',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _designatedCtrl,
                      decoration: _dec(
                        'Designated Person',
                        'Who owns this relationship?',
                      ),
                    ),
                    const SizedBox(height: 12),
                    InkWell(
                      onTap: _pickStatus,
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'Status',
                          suffixIcon: Icon(Icons.keyboard_arrow_down),
                        ),
                        child: Text(
                          _status == 'active'
                              ? 'Active (Ongoing Business & Invoicing)'
                              : 'Inactive',
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _addressCtrl,
                      maxLines: 3,
                      decoration: _dec(
                        'Address',
                        'Billing or registered address',
                      ),
                    ),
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
                    TextFormField(
                      controller: _projectCtrl,
                      decoration: _dec(
                        'Project Name (optional)',
                        'e.g. Website Redesign & SEO',
                        helper:
                            'Leave blank to auto-name using the customer or company name.',
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Services buying (optional)',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Consumer(
                      builder: (context, cRef, _) {
                        final asyncServices =
                            cRef.watch(adminServicePackagesProvider);
                        final services =
                            asyncServices.asData?.value ?? const [];
                        final q = _serviceSearchCtrl.text.trim().toLowerCase();
                        final filtered = q.isEmpty
                            ? services
                            : services
                                .where(
                                  (s) => s.name.toLowerCase().contains(q),
                                )
                                .toList();
                        return Container(
                          decoration: BoxDecoration(
                            border: Border.all(color: AppColors.border),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            children: [
                              Padding(
                                padding: const EdgeInsets.all(8),
                                child: TextField(
                                  controller: _serviceSearchCtrl,
                                  onChanged: (_) => setState(() {}),
                                  decoration: const InputDecoration(
                                    hintText: 'Search service packages...',
                                    prefixIcon: Icon(Icons.search, size: 18),
                                    isDense: true,
                                  ),
                                ),
                              ),
                              if (asyncServices.isLoading)
                                const LinearProgressIndicator(minHeight: 2),
                              ConstrainedBox(
                                constraints:
                                    const BoxConstraints(maxHeight: 210),
                                child: filtered.isEmpty
                                    ? const Padding(
                                        padding: EdgeInsets.all(16),
                                        child: Text(
                                          'No service packages found',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: AppColors.textMuted,
                                          ),
                                        ),
                                      )
                                    : ListView.builder(
                                        shrinkWrap: true,
                                        itemCount: filtered.length,
                                        itemBuilder: (_, idx) {
                                          final s = filtered[idx];
                                          final checked = _selectedServiceIds
                                              .contains(s.id);
                                          final price = _servicePrice(s);
                                          final cycle = _serviceCycle(s);
                                          return CheckboxListTile(
                                            dense: true,
                                            controlAffinity:
                                                ListTileControlAffinity.leading,
                                            value: checked,
                                            onChanged: (v) {
                                              setState(() {
                                                if (v == true) {
                                                  _selectedServiceIds.add(s.id);
                                                } else {
                                                  _selectedServiceIds
                                                      .remove(s.id);
                                                }
                                                _recomputeDealValue(services);
                                              });
                                            },
                                            title: Text(
                                              cycle.isNotEmpty
                                                  ? '${s.name} ($cycle)'
                                                  : s.name,
                                              style:
                                                  const TextStyle(fontSize: 13),
                                            ),
                                            secondary: price > 0
                                                ? Text(
                                                    formatCurrency(price),
                                                    style: const TextStyle(
                                                      fontSize: 12,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                                  )
                                                : null,
                                          );
                                        },
                                      ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _dealValueCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: _dec(
                        'Deal Value (₹)',
                        'e.g. 25000',
                        helper:
                            'Auto-summed from selected services, or enter a custom deal value.',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _paymentBookedCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: _dec(
                        'Payment Booked Now (₹)',
                        'e.g. 10000',
                        helper:
                            'If entered, creates a project + invoice with this payment booked.',
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed:
                        _saving ? null : () => Navigator.of(context).pop(false),
                    child: const Text('Cancel'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: _saving ? null : _submit,
                    child: _saving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text('Create sheet'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AdminLeadsTab extends ConsumerStatefulWidget {
  const _AdminLeadsTab({required this.onSubViewChanged});

  final ValueChanged<String> onSubViewChanged;

  @override
  ConsumerState<_AdminLeadsTab> createState() => _AdminLeadsTabState();
}

class _AdminLeadsTabState extends ConsumerState<_AdminLeadsTab> {
  final _searchCtrl = TextEditingController();
  String _query = '';
  String _statusFilter = 'all';
  String _subView = 'sheets'; // 'sheets' | 'team' | 'all'

  void _setSubView(String v) {
    setState(() => _subView = v);
    widget.onSubViewChanged(v);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final asyncLeads = ref.watch(adminLeadsProvider);
    const statuses = [
      ('all', 'All'),
      ('new', 'New'),
      ('contacted', 'Called'),
      ('follow_up', 'Called not picked'),
      ('interested', 'Zoom meet done'),
      ('qualified', 'Quotation provided'),
      ('converted', 'Converted'),
      ('won', 'Won'),
      ('lost', 'Dead'),
    ];

    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(adminLeadsProvider),
      child: asyncLeads.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorStateView(
          error: e,
          onRetry: () => ref.invalidate(adminLeadsProvider),
        ),
        data: (leads) {
          final filtered = leads.where((l) {
            final ls = l.status.toLowerCase();
            if (_statusFilter == 'won') {
              if (ls != 'won' && ls != 'converted') return false;
            } else if (_statusFilter != 'all' && ls != _statusFilter) {
              return false;
            }
            if (_query.isNotEmpty) {
              final q = _query.toLowerCase();
              final matchName = l.name.toLowerCase().contains(q);
              final matchCompany = (l.company ?? '').toLowerCase().contains(q);
              final matchEmail = (l.email ?? '').toLowerCase().contains(q);
              if (!matchName && !matchCompany && !matchEmail) return false;
            }
            return true;
          }).toList();

          final totalLeads = leads.length;
          final wonCount = leads
              .where(
                (l) =>
                    l.status.toLowerCase() == 'won' ||
                    l.status.toLowerCase() == 'converted',
              )
              .length;
          final openCount = leads
              .where(
                (l) =>
                    l.status.toLowerCase() != 'won' &&
                    l.status.toLowerCase() != 'converted' &&
                    l.status.toLowerCase() != 'lost',
              )
              .length;

          return Column(
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 2),
                child: Row(
                  children: [
                    ActionChip(
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      visualDensity: VisualDensity.compact,
                      avatar: const Icon(Icons.event_note_outlined, size: 16),
                      label: const Text('Follow-ups'),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const AdminFollowupsCalendarScreen(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ActionChip(
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      visualDensity: VisualDensity.compact,
                      avatar: const Icon(Icons.filter_alt_outlined, size: 16),
                      label: const Text('Segments'),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const AdminLeadSegmentsScreen(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ActionChip(
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      visualDensity: VisualDensity.compact,
                      avatar: const Icon(Icons.delete_outline, size: 16),
                      label: const Text('Trash'),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const AdminLeadsTrashScreen(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ActionChip(
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      visualDensity: VisualDensity.compact,
                      avatar: const Icon(Icons.add, size: 16),
                      label: const Text('New lead sheet'),
                      onPressed: () => _openNewLeadSheet(context, ref),
                    ),
                  ],
                ),
              ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                child: Row(
                  children: [
                    ChoiceChip(
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      visualDensity: VisualDensity.compact,
                      showCheckmark: false,
                      label: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.description_outlined, size: 15),
                          SizedBox(width: 6),
                          Text('Sheets 1'),
                        ],
                      ),
                      selected: _subView == 'sheets',
                      onSelected: (_) => _setSubView('sheets'),
                    ),
                    const SizedBox(width: 8),
                    ChoiceChip(
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      visualDensity: VisualDensity.compact,
                      showCheckmark: false,
                      label: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.trending_up, size: 15),
                          SizedBox(width: 6),
                          Text('All Leads'),
                        ],
                      ),
                      selected: _subView == 'all',
                      onSelected: (_) => _setSubView('all'),
                    ),
                  ],
                ),
              ),
              if (_subView == 'sheets')
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 96),
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            child: _LeadSummaryPill(
                              label: 'SHEETS',
                              value: '1',
                              color: AppColors.textPrimary,
                              bg: Colors.white,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _LeadSummaryPill(
                              label: 'LEADS',
                              value: '$totalLeads',
                              color: AppColors.textPrimary,
                              bg: Colors.white,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _LeadSummaryPill(
                              label: 'WON',
                              value: '$wonCount',
                              color: AppColors.success,
                              bg: const Color(0xFFECFDF5),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'LEAD SHEETS (1)',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textMuted,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Card(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () => _setSubView('all'),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  '• GENERAL',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.primary,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                const Text(
                                  'General / Unsorted Leads',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    Text(
                                      '$totalLeads',
                                      style: const TextStyle(
                                        fontSize: 24,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    const Text(
                                      'leads',
                                      style: TextStyle(
                                        color: AppColors.textMuted,
                                      ),
                                    ),
                                    const Spacer(),
                                    StatusBadge(status: '$openCount open'),
                                    const SizedBox(width: 6),
                                    StatusBadge(
                                      status: '$wonCount won',
                                      color: AppColors.success,
                                    ),
                                  ],
                                ),
                                if (totalLeads > 0) ...[
                                  const SizedBox(height: 10),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(6),
                                    child: SizedBox(
                                      height: 6,
                                      child: Row(
                                        children: [
                                          for (final st in statuses.skip(1))
                                            Builder(
                                              builder: (_) {
                                                final c = leads
                                                    .where(
                                                      (l) =>
                                                          l.status
                                                              .toLowerCase() ==
                                                          st.$1,
                                                    )
                                                    .length;
                                                if (c == 0) {
                                                  return const SizedBox.shrink();
                                                }
                                                return Expanded(
                                                  flex: c,
                                                  child: Container(
                                                    color: _leadDotColor(st.$1),
                                                  ),
                                                );
                                              },
                                            ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 12),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  children: [
                                    for (final st in statuses.skip(1))
                                      Builder(
                                        builder: (_) {
                                          final c = leads
                                              .where(
                                                (l) =>
                                                    l.status.toLowerCase() ==
                                                    st.$1,
                                              )
                                              .length;
                                          if (c == 0) {
                                            return const SizedBox.shrink();
                                          }
                                          final dot = _leadDotColor(st.$1);
                                          return Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 5,
                                            ),
                                            decoration: BoxDecoration(
                                              color: Colors.white,
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                              border: Border.all(
                                                color: AppColors.border,
                                              ),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Container(
                                                  width: 7,
                                                  height: 7,
                                                  decoration: BoxDecoration(
                                                    color: dot,
                                                    shape: BoxShape.circle,
                                                  ),
                                                ),
                                                const SizedBox(width: 6),
                                                Text(
                                                  '${st.$2} ',
                                                  style: const TextStyle(
                                                    fontSize: 11,
                                                    color: AppColors.textMuted,
                                                    fontWeight: FontWeight.w500,
                                                  ),
                                                ),
                                                Text(
                                                  '$c',
                                                  style: const TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w800,
                                                    color:
                                                        AppColors.textPrimary,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          );
                                        },
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                const Row(
                                  children: [
                                    CircleAvatar(
                                      radius: 12,
                                      backgroundColor: AppColors.surfaceMuted,
                                      child: Text(
                                        'A',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    SizedBox(width: 8),
                                    Text(
                                      'Assigned to Admin • Tap to open all leads',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: AppColors.textMuted,
                                      ),
                                    ),
                                    Spacer(),
                                    Icon(
                                      Icons.chevron_right,
                                      color: AppColors.textMuted,
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              else ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 2),
                child: Row(
                  children: [
                    Expanded(
                      child: _LeadSummaryPill(
                        label: 'LEADS',
                        value: '$totalLeads',
                        color: AppColors.primary,
                        bg: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _LeadSummaryPill(
                        label: 'OPEN',
                        value: '$openCount',
                        color: AppColors.info,
                        bg: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _LeadSummaryPill(
                        label: 'WON',
                        value: '$wonCount',
                        color: AppColors.success,
                        bg: const Color(0xFFECFDF5),
                      ),
                    ),
                  ],
                ),
              ),
              if (totalLeads > 0)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 2, 16, 2),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: SizedBox(
                      height: 6,
                      child: Row(
                        children: [
                          if (openCount > 0)
                            Expanded(
                              flex: openCount,
                              child: Container(color: AppColors.primary),
                            ),
                          if (wonCount > 0)
                            Expanded(
                              flex: wonCount,
                              child: Container(color: AppColors.success),
                            ),
                          if (totalLeads - openCount - wonCount > 0)
                            Expanded(
                              flex: totalLeads - openCount - wonCount,
                              child: Container(color: AppColors.danger),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: (v) => setState(() => _query = v.trim()),
                  decoration: const InputDecoration(
                    hintText: 'Search leads by name, company, email...',
                    prefixIcon: Icon(Icons.search, size: 18),
                    isDense: true,
                  ),
                ),
              ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(16, 2, 16, 4),
                child: Row(
                  children: statuses.map((s) {
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        visualDensity: VisualDensity.compact,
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
                        title: 'No matching leads',
                        icon: Icons.leaderboard_outlined,
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, idx) {
                          final lead = filtered[idx];
                          final contactLine = [lead.company, lead.phone]
                              .where((e) => e != null && e.trim().isNotEmpty)
                              .join(' • ');
                          return Card(
                            child: InkWell(
                              borderRadius: BorderRadius.circular(16),
                              onTap: () =>
                                  context.push('/admin/leads/${lead.id}'),
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            lead.name,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 15,
                                            ),
                                          ),
                                        ),
                                        StatusBadge(
                                          status: _leadStatusLabel(lead.status),
                                        ),
                                      ],
                                    ),
                                    if (contactLine.isNotEmpty) ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        contactLine,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: AppColors.textMuted,
                                        ),
                                      ),
                                    ],
                                    const SizedBox(height: 10),
                                    Row(
                                      children: [
                                        OutlinedButton(
                                          style: OutlinedButton.styleFrom(
                                            minimumSize: const Size(64, 32),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 12,
                                            ),
                                            textStyle: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          onPressed: () => context
                                              .push('/admin/leads/${lead.id}'),
                                          child: const Text('View'),
                                        ),
                                        const SizedBox(width: 8),
                                        OutlinedButton(
                                          style: OutlinedButton.styleFrom(
                                            minimumSize: const Size(60, 32),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 12,
                                            ),
                                            textStyle: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          onPressed: () =>
                                              Navigator.of(context).push(
                                            MaterialPageRoute<void>(
                                              builder: (_) =>
                                                  AdminEditLeadScreen(
                                                lead: lead,
                                              ),
                                            ),
                                          ),
                                          child: const Text('Edit'),
                                        ),
                                        if ((lead.phone ?? '').isNotEmpty) ...[
                                          const SizedBox(width: 8),
                                          FilledButton.icon(
                                            style: FilledButton.styleFrom(
                                              backgroundColor: AppColors.success,
                                              foregroundColor: Colors.white,
                                              minimumSize: const Size(0, 32),
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 12,
                                              ),
                                              textStyle: const TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                            onPressed: () => _dialLead(
                                              context,
                                              lead.phone!,
                                            ),
                                            icon: const Icon(
                                              Icons.call_outlined,
                                              size: 15,
                                            ),
                                            label: const Text('Call'),
                                          ),
                                        ],
                                        if (lead.source != null &&
                                            lead.source!.isNotEmpty) ...[
                                          const Spacer(),
                                          Text(
                                            lead.source!,
                                            style: const TextStyle(
                                              fontSize: 11,
                                              color: AppColors.textMuted,
                                            ),
                                          ),
                                        ],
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
            ],
          );
        },
      ),
    );
  }
}

class _AdminCustomersTab extends ConsumerStatefulWidget {
  const _AdminCustomersTab();

  @override
  ConsumerState<_AdminCustomersTab> createState() => _AdminCustomersTabState();
}

class _AdminCustomersTabState extends ConsumerState<_AdminCustomersTab> {
  final _searchCtrl = TextEditingController();
  String _query = '';
  String _timeFilter = 'All time';
  String _statusFilter = 'active';
  String _sortBy = 'value';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final asyncCustomers = ref.watch(adminCustomersProvider);
    const timeRanges = [
      'All time',
      'This month',
      'Today',
      'This quarter',
      'This year',
    ];

    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(adminCustomersProvider),
      child: asyncCustomers.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorStateView(
          error: e,
          onRetry: () => ref.invalidate(adminCustomersProvider),
        ),
        data: (customers) {
          final allInvoices =
              ref.watch(adminInvoicesProvider).asData?.value ?? const [];
          final now = DateTime.now();
          final invoices = allInvoices.where((inv) {
            if (_timeFilter == 'All time') return true;
            final dt = inv.issueDate != null
                ? DateTime.tryParse(inv.issueDate!)?.toLocal()
                : null;
            if (dt == null) return false;
            if (_timeFilter == 'Today') {
              return dt.year == now.year &&
                  dt.month == now.month &&
                  dt.day == now.day;
            }
            if (_timeFilter == 'This month') {
              return dt.year == now.year && dt.month == now.month;
            }
            if (_timeFilter == 'This quarter') {
              final qNow = ((now.month - 1) ~/ 3);
              final qDt = ((dt.month - 1) ~/ 3);
              return dt.year == now.year && qDt == qNow;
            }
            if (_timeFilter == 'This year') {
              return dt.year == now.year;
            }
            return true;
          }).toList();

          final totalMrr = customers.fold<double>(
            0,
            (sum, c) => sum + asDouble(c.raw['mrr'] ?? c.raw['monthly_mrr']),
          );
          final totalWorkAllTime = allInvoices.fold<double>(
            0,
            (sum, inv) => sum + inv.totalAmount,
          );
          final totalWorkBooked = invoices.fold<double>(
            0,
            (sum, inv) => sum + inv.totalAmount,
          );
          final totalPaid = invoices.fold<double>(
            0,
            (sum, inv) => sum + inv.paidAmount,
          );
          final totalPending = (totalWorkBooked - totalPaid)
              .clamp(0.0, double.infinity)
              .toDouble();

          final filtered = (_query.isEmpty
              ? List<CustomerModel>.from(customers)
              : customers.where((c) {
                  final q = _query.toLowerCase();
                  final matchName = c.name.toLowerCase().contains(q);
                  final matchComp =
                      (c.companyName ?? '').toLowerCase().contains(q);
                  final matchEmail = (c.email ?? '').toLowerCase().contains(q);
                  return matchName || matchComp || matchEmail;
                }).toList())
            ..sort((a, b) {
              if (_sortBy == 'name') {
                return (a.companyName ?? a.name)
                    .toLowerCase()
                    .compareTo((b.companyName ?? b.name).toLowerCase());
              }
              final aVal = invoices
                  .where((i) => i.customerId == a.id)
                  .fold<double>(0, (s, i) => s + i.totalAmount);
              final bVal = invoices
                  .where((i) => i.customerId == b.id)
                  .fold<double>(0, (s, i) => s + i.totalAmount);
              return bVal.compareTo(aVal);
            });

          return Column(
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
                child: Row(
                  children: timeRanges.map((t) {
                    final selected = _timeFilter == t;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(t),
                        selected: selected,
                        onSelected: (_) => setState(() => _timeFilter = t),
                      ),
                    );
                  }).toList(),
                ),
              ),
              SizedBox(
                height: 92,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    _ClientStatCard(
                      label: 'MRR',
                      value: formatCurrency(totalMrr),
                      subtitle: 'Monthly retainers · active clients',
                      color: AppColors.textPrimary,
                    ),
                    const SizedBox(width: 8),
                    _ClientStatCard(
                      label: 'WORK BOOKED',
                      value: formatCurrency(totalWorkBooked),
                      subtitle: _timeFilter,
                      color: AppColors.textPrimary,
                    ),
                    const SizedBox(width: 8),
                    _ClientStatCard(
                      label: 'PAYMENT BOOKED',
                      value: formatCurrency(totalPaid),
                      subtitle: 'Money received ($_timeFilter)',
                      color: AppColors.success,
                    ),
                    const SizedBox(width: 8),
                    _ClientStatCard(
                      label: 'TOTAL WORK (ALL TIME)',
                      value: formatCurrency(totalWorkAllTime),
                      subtitle: '${formatCurrency(totalPaid)} booked so far',
                      color: AppColors.textPrimary,
                    ),
                    const SizedBox(width: 8),
                    _ClientStatCard(
                      label: 'PENDING',
                      value: formatCurrency(totalPending),
                      subtitle: 'Still to collect →',
                      color: AppColors.danger,
                    ),
                  ],
                ),
              ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                child: Row(
                  children: [
                    ChoiceChip(
                      label: Text('Active ${customers.length}'),
                      selected: _statusFilter == 'active',
                      onSelected: (_) =>
                          setState(() => _statusFilter = 'active'),
                    ),
                    const SizedBox(width: 8),
                    ChoiceChip(
                      label: const Text('Inactive 0'),
                      selected: _statusFilter == 'inactive',
                      onSelected: (_) =>
                          setState(() => _statusFilter = 'inactive'),
                    ),
                    const SizedBox(width: 8),
                    ChoiceChip(
                      label: Text('All clients ${customers.length}'),
                      selected: _statusFilter == 'all',
                      onSelected: (_) => setState(() => _statusFilter = 'all'),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _searchCtrl,
                        onChanged: (v) => setState(() => _query = v.trim()),
                        decoration: const InputDecoration(
                          hintText: 'Search client, contact...',
                          prefixIcon: Icon(Icons.search, size: 18),
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 165,
                      child: AppPickerField<String>(
                        value: _sortBy,
                        isDense: true,
                        options: const [
                          AppPickerOption(
                            value: 'value',
                            label: 'Biggest value first',
                          ),
                          AppPickerOption(
                            value: 'name',
                            label: 'Name A–Z',
                          ),
                        ],
                        onSelected: (v) => setState(() => _sortBy = v),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: filtered.isEmpty
                    ? const EmptyStateView(
                        title: 'No matching customers',
                        icon: Icons.business_outlined,
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, idx) {
                          final c = filtered[idx];
                          final displayName = c.companyName ?? c.name;
                          final initials = displayName
                              .trim()
                              .split(' ')
                              .where((w) => w.isNotEmpty)
                              .take(2)
                              .map((w) => w[0].toUpperCase())
                              .join();
                          final sub = [c.name, c.phone, c.email]
                              .where(
                                (e) =>
                                    e != null &&
                                    e.isNotEmpty &&
                                    e != displayName,
                              )
                              .join(' • ');
                          return Card(
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        width: 40,
                                        height: 40,
                                        decoration: BoxDecoration(
                                          color: AppColors.primary.withValues(
                                            alpha: 0.1,
                                          ),
                                          borderRadius:
                                              BorderRadius.circular(10),
                                        ),
                                        alignment: Alignment.center,
                                        child: Text(
                                          initials.isEmpty ? 'C' : initials,
                                          style: const TextStyle(
                                            color: AppColors.primary,
                                            fontWeight: FontWeight.w800,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              displayName,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w700,
                                                fontSize: 15,
                                              ),
                                            ),
                                            if (sub.isNotEmpty) ...[
                                              const SizedBox(height: 2),
                                              Text(
                                                sub,
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  color: AppColors.textMuted,
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  Row(
                                    children: [
                                      Builder(
                                        builder: (_) {
                                          final adminUser =
                                              ref.watch(authProvider).user;
                                          final avatar =
                                              adminUser?.avatar ?? '';
                                          return CircleAvatar(
                                            radius: 10,
                                            backgroundColor:
                                                AppColors.primaryDark,
                                            backgroundImage: avatar.isNotEmpty
                                                ? CachedNetworkImageProvider(
                                                    Env.resolveUrl(avatar),
                                                  )
                                                : null,
                                            child: avatar.isNotEmpty
                                                ? null
                                                : const Text(
                                                    'A',
                                                    style: TextStyle(
                                                      fontSize: 9,
                                                      color: Colors.white,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                    ),
                                                  ),
                                          );
                                        },
                                      ),
                                      const SizedBox(width: 6),
                                      const Text(
                                        'Admin',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: AppColors.textMuted,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const Spacer(),
                                      OutlinedButton(
                                        style: OutlinedButton.styleFrom(
                                          minimumSize: const Size(0, 32),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                          ),
                                          textStyle:
                                              const TextStyle(fontSize: 12),
                                        ),
                                        onPressed: () => Navigator.of(context).push(
                                          MaterialPageRoute<void>(
                                            builder: (_) =>
                                                const AdminRecurringInvoicesScreen(),
                                          ),
                                        ),
                                        child: const Text('MRR'),
                                      ),
                                      const SizedBox(width: 6),
                                      OutlinedButton(
                                        style: OutlinedButton.styleFrom(
                                          minimumSize: const Size(0, 32),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                          ),
                                          textStyle:
                                              const TextStyle(fontSize: 12),
                                        ),
                                        onPressed: () =>
                                            Navigator.of(context).push(
                                          MaterialPageRoute<void>(
                                            builder: (_) =>
                                                AdminCustomerDetailScreen(
                                              customerId: c.id,
                                            ),
                                          ),
                                        ),
                                        child: const Text('Open →'),
                                      ),
                                      IconButton(
                                        icon: const Icon(
                                          Icons.delete_outline,
                                          color: AppColors.danger,
                                          size: 20,
                                        ),
                                        onPressed: () async {
                                          final ok = await showConfirmDialog(
                                            context,
                                            title: 'Delete Customer',
                                            message: 'Delete $displayName?',
                                            confirmLabel: 'Delete',
                                            destructive: true,
                                          );
                                          if (!ok) return;
                                          try {
                                            await ref
                                                .read(adminRepositoryProvider)
                                                .deleteCustomer(c.id);
                                            ref.invalidate(
                                              adminCustomersProvider,
                                            );
                                            if (context.mounted) {
                                              showAppSnackBar(
                                                context,
                                                'Customer deleted.',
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
                                      ),
                                    ],
                                  ),
                                ],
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
    );
  }

  void _showClientDetail(
    BuildContext context,
    CustomerModel c,
    List<InvoiceModel> clientInvoices,
  ) {
    final total = clientInvoices.fold<double>(0, (s, i) => s + i.totalAmount);
    final paid = clientInvoices.fold<double>(0, (s, i) => s + i.paidAmount);
    final pending = (total - paid).clamp(0.0, double.infinity).toDouble();

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              c.companyName ?? c.name,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            InfoRow(label: 'Contact', value: c.name),
            InfoRow(label: 'Phone', value: c.phone ?? '—'),
            InfoRow(label: 'Email', value: c.email ?? '—'),
            InfoRow(label: 'Work Booked', value: formatCurrency(total)),
            InfoRow(label: 'Payment Booked', value: formatCurrency(paid)),
            InfoRow(label: 'Pending', value: formatCurrency(pending)),
            if (clientInvoices.isNotEmpty) ...[
              const SizedBox(height: 12),
              const Text(
                'Invoices',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              ...clientInvoices.take(5).map(
                    (inv) => ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(inv.invoiceNumber),
                      trailing: StatusBadge(status: inv.status),
                      onTap: () {
                        Navigator.pop(ctx);
                        context.push('/admin/invoices/${inv.id}');
                      },
                    ),
                  ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ClientStatCard extends StatelessWidget {
  const _ClientStatCard({
    required this.label,
    required this.value,
    required this.subtitle,
    required this.color,
  });

  final String label;
  final String value;
  final String subtitle;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 150,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: AppColors.textMuted,
            ),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              maxLines: 1,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 10, color: AppColors.textMuted),
          ),
        ],
      ),
    );
  }
}

class AdminLeadDetailScreen extends ConsumerStatefulWidget {
  const AdminLeadDetailScreen({super.key, required this.leadId});

  final int leadId;

  @override
  ConsumerState<AdminLeadDetailScreen> createState() =>
      _AdminLeadDetailScreenState();
}

class _AdminLeadDetailScreenState extends ConsumerState<AdminLeadDetailScreen> {
  final _noteCtrl = TextEditingController();

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final asyncLead = ref.watch(adminLeadDetailProvider(widget.leadId));
    const statuses = [
      'new',
      'contacted',
      'qualified',
      'proposal',
      'negotiation',
      'won',
      'lost',
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin Lead Detail'),
        actions: [
          IconButton(
            tooltip: 'Delete Lead',
            icon: const Icon(Icons.delete_outline, color: AppColors.danger),
            onPressed: () async {
              final ok = await showConfirmDialog(
                context,
                title: 'Delete Lead',
                message: 'Permanently delete this lead?',
                confirmLabel: 'Delete',
                destructive: true,
              );
              if (!ok || !context.mounted) return;
              try {
                await ref
                    .read(adminRepositoryProvider)
                    .deleteLead(widget.leadId);
                ref.invalidate(adminLeadsProvider);
                if (context.mounted) {
                  showAppSnackBar(context, 'Lead deleted successfully.');
                  context.pop();
                }
              } on ApiException catch (e) {
                if (context.mounted) {
                  showAppSnackBar(context, e.detailedMessage, isError: true);
                }
              } catch (e) {
                if (context.mounted) {
                  showAppSnackBar(context, e.toString(), isError: true);
                }
              }
            },
          ),
        ],
      ),
      body: asyncLead.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorStateView(
          error: e,
          onRetry: () => ref.invalidate(adminLeadDetailProvider(widget.leadId)),
        ),
        data: (lead) {
          final currentStatus =
              statuses.contains(lead.status) ? lead.status : 'new';
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: AppColors.heroGradient,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            (lead.source ?? 'LEAD').toUpperCase(),
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.6,
                            ),
                          ),
                        ),
                        Container(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: StatusBadge(
                            status: _leadStatusLabel(lead.status),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      lead.name,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      InfoRow(label: 'Company', value: lead.company ?? '—'),
                      InfoRow(label: 'Phone', value: lead.phone ?? '—'),
                      InfoRow(label: 'Email', value: lead.email ?? '—'),
                      const SizedBox(height: 12),
                      AppPickerField<String>(
                        value: currentStatus,
                        labelText: 'Pipeline Status',
                        options: statuses
                            .map(
                              (s) => AppPickerOption(
                                value: s,
                                label: _leadStatusLabel(s),
                              ),
                            )
                            .toList(),
                        onSelected: (v) async {
                          if (v == lead.status) return;
                          await ref
                              .read(adminRepositoryProvider)
                              .updateLeadStatus(widget.leadId, v);
                          ref.invalidate(
                            adminLeadDetailProvider(widget.leadId),
                          );
                          ref.invalidate(adminLeadsProvider);
                        },
                      ),
                      const SizedBox(height: 12),
                      if ((lead.phone ?? '').isNotEmpty) ...[
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.success,
                            foregroundColor: Colors.white,
                          ),
                          onPressed: () => _dialLead(context, lead.phone!),
                          icon: const Icon(Icons.call_outlined),
                          label: Text('Call ${lead.phone}'),
                        ),
                        const SizedBox(height: 8),
                      ],
                      if (lead.status.toLowerCase() == 'converted')
                        const StatusBadge(status: 'Converted to Customer')
                      else
                        FilledButton.icon(
                          onPressed: () async {
                            final ok = await showConfirmDialog(
                              context,
                              title: 'Convert to Customer',
                              message:
                                  'Convert ${lead.name} into an active customer?',
                              confirmLabel: 'Convert',
                            );
                            if (!ok) return;
                            try {
                              await ref
                                  .read(adminRepositoryProvider)
                                  .convertLead(widget.leadId);
                              ref.invalidate(
                                adminLeadDetailProvider(widget.leadId),
                              );
                              ref.invalidate(adminCustomersProvider);
                              ref.invalidate(adminLeadsProvider);
                              if (context.mounted) {
                                showAppSnackBar(
                                  context,
                                  'Lead converted to customer.',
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
                          icon: const Icon(Icons.swap_horiz),
                          label: const Text('Convert to Customer'),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              const SectionHeader(title: 'Notes'),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _noteCtrl,
                      decoration: const InputDecoration(hintText: 'Add note...'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: () async {
                      if (_noteCtrl.text.trim().isEmpty) return;
                      await ref
                          .read(adminRepositoryProvider)
                          .addLeadNote(widget.leadId, _noteCtrl.text.trim());
                      _noteCtrl.clear();
                      ref.invalidate(adminLeadDetailProvider(widget.leadId));
                    },
                    icon: const Icon(Icons.add),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ...lead.notes.map(
                (n) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Card(
                    child: ListTile(
                      title: Text(n.note),
                      subtitle: Text(formatDisplayDateTime(n.createdAt)),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline, size: 18),
                        onPressed: () async {
                          await ref
                              .read(adminRepositoryProvider)
                              .deleteLeadNote(widget.leadId, n.id);
                          ref.invalidate(
                            adminLeadDetailProvider(widget.leadId),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class AdminEditLeadScreen extends ConsumerStatefulWidget {
  const AdminEditLeadScreen({super.key, this.lead});

  final LeadModel? lead;

  @override
  ConsumerState<AdminEditLeadScreen> createState() =>
      _AdminEditLeadScreenState();
}

class _AdminEditLeadScreenState extends ConsumerState<AdminEditLeadScreen> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _emailCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _compCtrl;
  final List<TextEditingController> _extraPhones = [];
  final List<FocusNode> _extraPhoneFocusNodes = [];
  String? _source;
  late String _status;
  String _sheet = 'General / Unsorted Leads';
  bool _saving = false;
  String? _errorMsg;
  final _formKey = GlobalKey<FormState>();

  static const _statusList = [
    'new',
    'contacted',
    'follow_up',
    'interested',
    'qualified',
    'converted',
    'won',
    'lost',
  ];

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.lead?.name ?? '');
    _emailCtrl = TextEditingController(text: widget.lead?.email ?? '');
    _phoneCtrl = TextEditingController(text: widget.lead?.phone ?? '');
    _compCtrl = TextEditingController(text: widget.lead?.company ?? '');
    _source = widget.lead?.source;
    final st = (widget.lead?.status ?? 'new').toLowerCase();
    _status = _statusList.contains(st) ? st : 'new';
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _compCtrl.dispose();
    for (final c in _extraPhones) {
      c.dispose();
    }
    for (final f in _extraPhoneFocusNodes) {
      f.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _errorMsg = null;
    });
    try {
      if (widget.lead == null) {
        await ref.read(adminRepositoryProvider).createLead(
              name: _nameCtrl.text.trim(),
              email: _emailCtrl.text.trim(),
              phone: _phoneCtrl.text.trim(),
              company: _compCtrl.text.trim(),
              source: _source,
              status: _status,
            );
      } else {
        final newEmail = _emailCtrl.text.trim();
        final newPhone = _phoneCtrl.text.trim();
        final payload = <String, dynamic>{
          'name': _nameCtrl.text.trim(),
          'company': _compCtrl.text.trim(),
          if (_source != null) 'source': _source,
          'status': _status,
        };
        if (newEmail.isNotEmpty &&
            newEmail != (widget.lead!.email ?? '').trim()) {
          payload['email'] = newEmail;
        }
        if (newPhone.isNotEmpty &&
            newPhone != (widget.lead!.phone ?? '').trim()) {
          payload['phone'] = newPhone;
        }
        await ref
            .read(adminRepositoryProvider)
            .updateLead(widget.lead!.id, payload);
        ref.invalidate(adminLeadDetailProvider(widget.lead!.id));
      }
      ref.invalidate(adminLeadsProvider);
      if (mounted) {
        showAppSnackBar(
          context,
          widget.lead == null ? 'Lead created.' : 'Lead updated.',
        );
        Navigator.of(context).pop();
      }
    } catch (e) {
      setState(() {
        _saving = false;
        _errorMsg = e
            .toString()
            .replaceFirst(RegExp(r'^ApiException\([^)]*message:\s*'), '')
            .replaceFirst(RegExp(r'\)$'), '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isCreate = widget.lead == null;
    return Scaffold(
      appBar: AppBar(title: Text(isCreate ? 'Add Lead' : 'Edit Lead')),
      body: Form(
        key: _formKey,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  FormErrorBanner(message: _errorMsg),
                  TextFormField(
                    controller: _nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Lead / Contact Name *',
                      hintText: 'e.g. Rahul Sharma',
                    ),
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? 'Required' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Email Address *',
                      hintText: 'e.g. prospect@company.com',
                    ),
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) return 'Required';
                      if (!v.trim().contains('@')) {
                        return 'Enter a valid email';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _phoneCtrl,
                    keyboardType: TextInputType.phone,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(
                      labelText: 'Phone / Mobile Number',
                      hintText: 'e.g. +91 98765 43210',
                    ),
                  ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Additional Mobile Numbers',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 32),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                      ),
                      onPressed: () {
                        final node = FocusNode();
                        setState(() {
                          _extraPhones.add(TextEditingController());
                          _extraPhoneFocusNodes.add(node);
                        });
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          if (mounted) node.requestFocus();
                        });
                      },
                      icon: const Icon(Icons.add, size: 15),
                      label: const Text('Add number'),
                    ),
                  ],
                ),
                for (var i = 0; i < _extraPhones.length; i++) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _extraPhones[i],
                          focusNode: _extraPhoneFocusNodes[i],
                          keyboardType: TextInputType.phone,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          decoration: InputDecoration(
                            labelText: 'Additional Number ${i + 1}',
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, size: 18),
                        onPressed: () => setState(() {
                          _extraPhones[i].dispose();
                          _extraPhones.removeAt(i);
                          _extraPhoneFocusNodes[i].dispose();
                          _extraPhoneFocusNodes.removeAt(i);
                        }),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 12),
                TextField(
                  controller: _compCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Company / Organization',
                    hintText: 'e.g. Acme Innovations Pvt Ltd',
                  ),
                ),
                const SizedBox(height: 12),
                InkWell(
                  onTap: () async {
                    const sources = [
                      (null, 'Select Lead Source'),
                      ('instagram', 'Instagram'),
                      ('facebook', 'Facebook'),
                      ('website', 'Website'),
                      ('referral', 'Referral'),
                      ('linkedin', 'LinkedIn'),
                      ('other', 'Other'),
                    ];
                    final picked = await showModalBottomSheet<String?>(
                      context: context,
                      shape: const RoundedRectangleBorder(
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(20),
                        ),
                      ),
                      builder: (pCtx) => ListView(
                        shrinkWrap: true,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        children: sources
                            .map(
                              (s) => ListTile(
                                title: Text(s.$2),
                                trailing: _source?.toLowerCase() == s.$1
                                    ? const Icon(
                                        Icons.check,
                                        color: AppColors.primary,
                                      )
                                    : null,
                                onTap: () => Navigator.pop(
                                  pCtx,
                                  s.$1 ?? '__none__',
                                ),
                              ),
                            )
                            .toList(),
                      ),
                    );
                    if (picked != null) {
                      setState(
                        () => _source = picked == '__none__' ? null : picked,
                      );
                    }
                  },
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Lead Source',
                      suffixIcon: Icon(Icons.arrow_drop_down),
                    ),
                    child: Text(
                      _source == null || _source!.isEmpty
                          ? 'Select Lead Source'
                          : _source![0].toUpperCase() + _source!.substring(1),
                      style: TextStyle(
                        color: (_source == null || _source!.isEmpty)
                            ? AppColors.textMuted.withValues(alpha: 0.6)
                            : AppColors.textPrimary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                InkWell(
                  onTap: () async {
                    final picked = await showModalBottomSheet<String>(
                      context: context,
                      shape: const RoundedRectangleBorder(
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(20),
                        ),
                      ),
                      builder: (pCtx) => ListView(
                        shrinkWrap: true,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        children: _statusList
                            .map(
                              (s) => ListTile(
                                title: Text(_leadStatusLabel(s)),
                                trailing: _status == s
                                    ? const Icon(
                                        Icons.check,
                                        color: AppColors.primary,
                                      )
                                    : null,
                                onTap: () => Navigator.pop(pCtx, s),
                              ),
                            )
                            .toList(),
                      ),
                    );
                    if (picked != null) setState(() => _status = picked);
                  },
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Pipeline Status',
                      suffixIcon: Icon(Icons.arrow_drop_down),
                    ),
                    child: Text(_leadStatusLabel(_status)),
                  ),
                ),
                const SizedBox(height: 12),
                AppPickerField<String>(
                  value: _sheet,
                  labelText: 'Lead Sheet',
                  helperText:
                      'Defaults to General / Unsorted Leads if left unselected.',
                  options: const [
                    AppPickerOption(
                      value: 'General / Unsorted Leads',
                      label: 'General / Unsorted Leads',
                    ),
                  ],
                  onSelected: (v) => setState(() => _sheet = v),
                ),
              ],
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Row(
                children: [
                  TextButton(
                    onPressed:
                        _saving ? null : () => Navigator.of(context).pop(),
                    child: const Text('Cancel'),
                  ),
                  const Spacer(),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(130, 44),
                    ),
                    onPressed: _saving ? null : _save,
                    child: Text(
                      _saving
                          ? (isCreate ? 'Creating...' : 'Updating...')
                          : (isCreate ? 'Create Lead' : 'Update Lead'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      ),
    );
  }
}

Future<void> _openEditLead(
  BuildContext context,
  WidgetRef ref,
  LeadModel lead,
) async {
  final nameCtrl = TextEditingController(text: lead.name);
  final emailCtrl = TextEditingController(text: lead.email ?? '');
  final phoneCtrl = TextEditingController(text: lead.phone ?? '');
  final compCtrl = TextEditingController(text: lead.company ?? '');
  String? source = lead.source;
  String status = lead.status.toLowerCase();
  const statusList = [
    'new',
    'contacted',
    'follow_up',
    'interested',
    'qualified',
    'converted',
    'won',
    'lost',
  ];
  if (!statusList.contains(status)) status = 'new';

  final saved = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheetState) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          20,
          20,
          MediaQuery.of(ctx).viewInsets.bottom + 20,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Edit Lead',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: nameCtrl,
                decoration:
                    const InputDecoration(labelText: 'Lead / Contact Name *'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: emailCtrl,
                decoration: const InputDecoration(labelText: 'Email Address *'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: phoneCtrl,
                keyboardType: TextInputType.phone,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration:
                    const InputDecoration(labelText: 'Phone / Mobile Number'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: compCtrl,
                decoration:
                    const InputDecoration(labelText: 'Company / Organization'),
              ),
              const SizedBox(height: 10),
              AppPickerField<String>(
                value: const [
                  'instagram',
                  'facebook',
                  'website',
                  'referral',
                  'linkedin',
                  'other',
                ].contains(source?.toLowerCase())
                    ? source!.toLowerCase()
                    : '',
                labelText: 'Lead Source',
                options: const [
                  AppPickerOption(value: '', label: 'Select Lead Source'),
                  AppPickerOption(value: 'instagram', label: 'Instagram'),
                  AppPickerOption(value: 'facebook', label: 'Facebook'),
                  AppPickerOption(value: 'website', label: 'Website'),
                  AppPickerOption(value: 'referral', label: 'Referral'),
                  AppPickerOption(value: 'linkedin', label: 'LinkedIn'),
                  AppPickerOption(value: 'other', label: 'Other'),
                ],
                onSelected: (v) =>
                    setSheetState(() => source = v.isEmpty ? null : v),
              ),
              const SizedBox(height: 10),
              AppPickerField<String>(
                value: status,
                labelText: 'Pipeline Status',
                options: statusList
                    .map(
                      (s) => AppPickerOption(
                        value: s,
                        label: _leadStatusLabel(s),
                      ),
                    )
                    .toList(),
                onSelected: (v) => setSheetState(() => status = v),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: () async {
                        try {
                          await ref
                              .read(adminRepositoryProvider)
                              .updateLead(lead.id, {
                            'name': nameCtrl.text.trim(),
                            'email': emailCtrl.text.trim(),
                            'phone': phoneCtrl.text.trim(),
                            'company': compCtrl.text.trim(),
                            if (source != null) 'source': source,
                            'status': status,
                          });
                          if (ctx.mounted) Navigator.pop(ctx, true);
                        } catch (e) {
                          if (ctx.mounted) {
                            showAppSnackBar(ctx, e.toString(), isError: true);
                          }
                        }
                      },
                      child: const Text('Update Lead'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Future.delayed(const Duration(milliseconds: 300), () {
    nameCtrl.dispose();
    emailCtrl.dispose();
    phoneCtrl.dispose();
    compCtrl.dispose();
  });

  if (saved == true) {
    ref.invalidate(adminLeadsProvider);
    if (context.mounted) showAppSnackBar(context, 'Lead updated.');
  }
}

Future<void> _openNewLeadSheet(BuildContext context, WidgetRef ref) async {
  final created = await Navigator.of(context).push<bool>(
    MaterialPageRoute<bool>(
      builder: (_) => const AdminNewLeadSheetScreen(),
    ),
  );
  if (created == true && context.mounted) {
    showAppSnackBar(context, 'Lead sheet created.');
  }
}

class AdminNewLeadSheetScreen extends ConsumerStatefulWidget {
  const AdminNewLeadSheetScreen({super.key});

  @override
  ConsumerState<AdminNewLeadSheetScreen> createState() =>
      _AdminNewLeadSheetScreenState();
}

class _AdminNewLeadSheetScreenState
    extends ConsumerState<AdminNewLeadSheetScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _catCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  String _accentColor = 'Navy';
  bool _saving = false;
  String? _errorMsg;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _catCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _errorMsg = null;
    });
    try {
      await ref.read(adminRepositoryProvider).createLeadSegment({
        'name': _nameCtrl.text.trim(),
        'description': _descCtrl.text.trim(),
        'category': _catCtrl.text.trim(),
        'color': _accentColor.toLowerCase(),
        'is_shared': true,
        'rules': {
          'groups': [
            [
              {
                'field': 'status',
                'operator': 'in',
                'value': ['new'],
              },
            ],
          ],
        },
      });
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _errorMsg = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('New lead sheet')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            FormErrorBanner(message: _errorMsg),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextFormField(
                      controller: _nameCtrl,
                      decoration: InputDecoration(
                        labelText: 'Sheet Name *',
                        hintText: 'e.g. Website Leads, D2C Brands — Outreach',
                        hintStyle: TextStyle(
                          color: AppColors.textMuted.withValues(alpha: 0.55),
                        ),
                        floatingLabelBehavior: FloatingLabelBehavior.always,
                      ),
                      validator: (v) =>
                          (v == null || v.trim().isEmpty) ? 'Required' : null,
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _catCtrl,
                            decoration: InputDecoration(
                              labelText: 'Category',
                              hintText: 'Inbound',
                              hintStyle: TextStyle(
                                color: AppColors.textMuted
                                    .withValues(alpha: 0.55),
                              ),
                              floatingLabelBehavior:
                                  FloatingLabelBehavior.always,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: AppPickerField<String>(
                            value: _accentColor,
                            labelText: 'Accent Color',
                            options: const [
                              AppPickerOption(value: 'Navy', label: 'Navy'),
                              AppPickerOption(value: 'Indigo', label: 'Indigo'),
                              AppPickerOption(
                                value: 'Emerald',
                                label: 'Emerald',
                              ),
                              AppPickerOption(value: 'Amber', label: 'Amber'),
                              AppPickerOption(value: 'Rose', label: 'Rose'),
                            ],
                            onSelected: (v) =>
                                setState(() => _accentColor = v),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _descCtrl,
                      maxLines: 3,
                      decoration: InputDecoration(
                        labelText: 'Description (optional)',
                        hintText:
                            'Short note on where these leads come from or how the team should work them.',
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
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed:
                        _saving ? null : () => Navigator.of(context).pop(false),
                    child: const Text('Cancel'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: _saving ? null : _submit,
                    child: _saving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text('Create sheet'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> _dialLead(BuildContext context, String phone) async {
  final cleaned = phone.replaceAll(RegExp(r'[^0-9+]'), '');
  await Clipboard.setData(ClipboardData(text: cleaned.isNotEmpty ? cleaned : phone));
  final uri = Uri(scheme: 'tel', path: cleaned.isNotEmpty ? cleaned : phone);
  final launched = await launchUrl(uri);
  if (!launched && context.mounted) {
    showAppSnackBar(context, 'Phone copied: $phone');
  }
}

Color _leadDotColor(String status) {
  switch (status.toLowerCase().trim()) {
    case 'new':
      return const Color(0xFF2563EB);
    case 'contacted':
      return const Color(0xFF0891B2);
    case 'follow_up':
      return const Color(0xFFF59E0B);
    case 'interested':
      return const Color(0xFF8B5CF6);
    case 'qualified':
      return const Color(0xFFEC4899);
    case 'converted':
    case 'won':
      return const Color(0xFF10B981);
    case 'lost':
      return const Color(0xFFEF4444);
    default:
      return AppColors.textMuted;
  }
}

String _leadStatusLabel(String status) {
  switch (status.toLowerCase().trim()) {
    case 'new':
      return 'New';
    case 'contacted':
      return 'Called';
    case 'follow_up':
      return 'Called not picked';
    case 'interested':
      return 'Zoom meet done';
    case 'qualified':
      return 'Quotation provided';
    case 'converted':
      return 'Converted';
    case 'won':
      return 'Won';
    case 'lost':
      return 'Dead';
    default:
      return status;
  }
}

class _LeadSummaryPill extends StatelessWidget {
  const _LeadSummaryPill({
    required this.label,
    required this.value,
    required this.color,
    required this.bg,
  });

  final String label;
  final String value;
  final Color color;
  final Color bg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

