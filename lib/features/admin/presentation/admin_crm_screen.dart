import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../staff/domain/staff_models.dart';
import '../data/admin_repository.dart';
import 'admin_leads_extras_screen.dart';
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
        onPressed: () => onLeads
            ? _openCreateLead(context, ref)
            : _openCreateCustomer(context, ref),
        icon: const Icon(Icons.add),
        label: Text(onLeads ? 'New Lead' : 'New Customer'),
      ),
      body: TabBarView(
        controller: _tabController,
        children: const [
          _AdminLeadsTab(),
          _AdminCustomersTab(),
        ],
      ),
    );
  }

  Future<void> _openCreateLead(BuildContext context, WidgetRef ref) async {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final companyCtrl = TextEditingController();
    final valCtrl = TextEditingController();

    final created = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Create Lead'),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Name'),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Required' : null,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: companyCtrl,
                  decoration: const InputDecoration(labelText: 'Company'),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'Phone'),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(labelText: 'Email'),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: valCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Est. Value'),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              if (!formKey.currentState!.validate()) return;
              try {
                await ref.read(adminRepositoryProvider).createLead(
                      name: nameCtrl.text.trim(),
                      company: companyCtrl.text.trim(),
                      phone: phoneCtrl.text.trim(),
                      email: emailCtrl.text.trim(),
                      estimatedValue: double.tryParse(valCtrl.text.trim()),
                    );
                if (ctx.mounted) Navigator.of(ctx).pop(true);
              } catch (e) {
                if (ctx.mounted) {
                  showAppSnackBar(ctx, e.toString(), isError: true);
                }
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (created == true) ref.invalidate(adminLeadsProvider);
  }

  Future<void> _openCreateCustomer(BuildContext context, WidgetRef ref) async {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController();
    final companyCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();

    final created = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Customer'),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Contact Name'),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Required' : null,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: companyCtrl,
                  decoration: const InputDecoration(labelText: 'Company Name'),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(labelText: 'Email'),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'Phone'),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              if (!formKey.currentState!.validate()) return;
              try {
                await ref.read(adminRepositoryProvider).createCustomer(
                      name: nameCtrl.text.trim(),
                      companyName: companyCtrl.text.trim(),
                      email: emailCtrl.text.trim(),
                      phone: phoneCtrl.text.trim(),
                    );
                if (ctx.mounted) Navigator.of(ctx).pop(true);
              } catch (e) {
                if (ctx.mounted) {
                  showAppSnackBar(ctx, e.toString(), isError: true);
                }
              }
            },
            child: const Text('Create'),
          ),
        ],
      ),
    );
    if (created == true) {
      ref.invalidate(adminCustomersProvider);
      ref.invalidate(adminLookupsProvider);
    }
  }
}

class _AdminLeadsTab extends ConsumerStatefulWidget {
  const _AdminLeadsTab();

  @override
  ConsumerState<_AdminLeadsTab> createState() => _AdminLeadsTabState();
}

class _AdminLeadsTabState extends ConsumerState<_AdminLeadsTab> {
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
    final asyncLeads = ref.watch(adminLeadsProvider);
    const statuses = [
      ('all', 'All'),
      ('new', 'New'),
      ('contacted', 'Contacted'),
      ('follow_up', 'Follow Up'),
      ('interested', 'Interested'),
      ('qualified', 'Qualified'),
      ('converted', 'Converted'),
      ('won', 'Won'),
      ('lost', 'Lost'),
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
            if (_statusFilter != 'all' &&
                l.status.toLowerCase() != _statusFilter) {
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

          return Column(
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: Row(
                  children: [
                    ActionChip(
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
                      avatar: const Icon(Icons.delete_outline, size: 16),
                      label: const Text('Trash'),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const AdminLeadsTrashScreen(),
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
                    hintText: 'Search leads by name, company, email...',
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
                        title: 'No matching leads',
                        icon: Icons.leaderboard_outlined,
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, idx) {
                          final lead = filtered[idx];
                          return Card(
                child: ListTile(
                  onTap: () => context.push('/admin/leads/${lead.id}'),
                  title: Text(
                    lead.name,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    [
                      lead.company,
                      lead.phone,
                      if (lead.estimatedValue != null)
                        formatCurrency(lead.estimatedValue!),
                    ].where((e) => e != null && e.isNotEmpty).join(' • '),
                  ),
                  trailing: StatusBadge(status: lead.status),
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
}

class _AdminCustomersTab extends ConsumerWidget {
  const _AdminCustomersTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncCustomers = ref.watch(adminCustomersProvider);
    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(adminCustomersProvider),
      child: asyncCustomers.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorStateView(
          error: e,
          onRetry: () => ref.invalidate(adminCustomersProvider),
        ),
        data: (customers) {
          if (customers.isEmpty) {
            return const EmptyStateView(
              title: 'No customers yet',
              icon: Icons.business_outlined,
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: customers.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, idx) {
              final c = customers[idx];
              return Card(
                child: ListTile(
                  title: Text(
                    c.companyName ?? c.name,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    [c.name, c.email, c.phone]
                        .where((e) => e != null && e.isNotEmpty)
                        .join(' • '),
                  ),
                  trailing: IconButton(
                    icon: const Icon(
                      Icons.delete_outline,
                      color: AppColors.danger,
                    ),
                    onPressed: () async {
                      final ok = await showConfirmDialog(
                        context,
                        title: 'Delete Customer',
                        message: 'Delete ${c.companyName ?? c.name}?',
                        confirmLabel: 'Delete',
                        destructive: true,
                      );
                      if (!ok) return;
                      await ref
                          .read(adminRepositoryProvider)
                          .deleteCustomer(c.id);
                      ref.invalidate(adminCustomersProvider);
                    },
                  ),
                ),
              );
            },
          );
        },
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
              await ref
                  .read(adminRepositoryProvider)
                  .deleteLead(widget.leadId);
              ref.invalidate(adminLeadsProvider);
              if (context.mounted) context.pop();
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
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        lead.name,
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 8),
                      InfoRow(label: 'Company', value: lead.company ?? '—'),
                      InfoRow(label: 'Phone', value: lead.phone ?? '—'),
                      InfoRow(label: 'Email', value: lead.email ?? '—'),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: currentStatus,
                        decoration:
                            const InputDecoration(labelText: 'Pipeline Status'),
                        items: statuses
                            .map(
                              (s) => DropdownMenuItem(
                                value: s,
                                child: Text(s.toUpperCase()),
                              ),
                            )
                            .toList(),
                        onChanged: (v) async {
                          if (v == null || v == lead.status) return;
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

