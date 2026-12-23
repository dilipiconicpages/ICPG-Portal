import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../data/staff_repository.dart';
import '../domain/staff_models.dart';

final staffLeadsProvider = FutureProvider<List<LeadModel>>((ref) {
  return ref.watch(staffRepositoryProvider).getLeads();
});

final staffLeadDetailProvider =
    FutureProvider.family<LeadModel, int>((ref, id) {
  return ref.watch(staffRepositoryProvider).getLead(id);
});

final staffFollowupsCalendarProvider =
    FutureProvider<List<FollowupModel>>((ref) {
  return ref.watch(staffRepositoryProvider).getFollowupsCalendar();
});

final staffSalesTrackingProvider =
    FutureProvider<Map<String, dynamic>>((ref) {
  return ref.watch(staffRepositoryProvider).getSalesTracking();
});

class StaffSalesScreen extends ConsumerWidget {
  const StaffSalesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Sales & Leads'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Leads'),
              Tab(text: 'Follow-Ups'),
              Tab(text: 'Tracking'),
            ],
          ),
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => _openCreateLeadDialog(context, ref),
          icon: const Icon(Icons.person_add_outlined),
          label: const Text('New Lead'),
        ),
        body: const TabBarView(
          children: [
            _StaffLeadsTab(),
            _StaffFollowupsTab(),
            _StaffSalesTrackingTab(),
          ],
        ),
      ),
    );
  }

  Future<void> _openCreateLeadDialog(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final companyCtrl = TextEditingController();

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
                  controller: companyCtrl,
                  decoration: const InputDecoration(labelText: 'Company'),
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
                await ref.read(staffRepositoryProvider).createLead(
                      name: nameCtrl.text.trim(),
                      phone: phoneCtrl.text.trim(),
                      email: emailCtrl.text.trim(),
                      company: companyCtrl.text.trim(),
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
      ref.invalidate(staffLeadsProvider);
    }
  }
}

class _StaffLeadsTab extends ConsumerWidget {
  const _StaffLeadsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncLeads = ref.watch(staffLeadsProvider);

    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(staffLeadsProvider),
      child: asyncLeads.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorStateView(
          error: e,
          onRetry: () => ref.invalidate(staffLeadsProvider),
        ),
        data: (leads) {
          if (leads.isEmpty) {
            return const EmptyStateView(
              title: 'No leads assigned',
              subtitle: 'Tap "New Lead" to create a sales lead.',
              icon: Icons.leaderboard_outlined,
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: leads.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, idx) {
              final lead = leads[idx];
              return Card(
                child: ListTile(
                  onTap: () => context.push('/staff/leads/${lead.id}'),
                  title: Text(
                    lead.name,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    [lead.company, lead.phone, lead.email]
                        .where((e) => e != null && e.isNotEmpty)
                        .join(' • '),
                  ),
                  trailing: StatusBadge(status: lead.status),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _StaffFollowupsTab extends ConsumerWidget {
  const _StaffFollowupsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncFollowups = ref.watch(staffFollowupsCalendarProvider);

    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(staffFollowupsCalendarProvider),
      child: asyncFollowups.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorStateView(
          error: e,
          onRetry: () => ref.invalidate(staffFollowupsCalendarProvider),
        ),
        data: (items) {
          if (items.isEmpty) {
            return const EmptyStateView(
              title: 'No scheduled follow-ups',
              subtitle: 'Upcoming lead follow-ups appear here.',
              icon: Icons.event_note_outlined,
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, idx) {
              final f = items[idx];
              return Card(
                child: ListTile(
                  onTap: f.leadId != null
                      ? () => context.push('/staff/leads/${f.leadId}')
                      : null,
                  title: Text(
                    f.title,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    '${f.leadName ?? 'Lead'} • ${formatDisplayDateTime(f.scheduledAt)}',
                  ),
                  trailing: StatusBadge(status: f.status),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _StaffSalesTrackingTab extends ConsumerWidget {
  const _StaffSalesTrackingTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncTracking = ref.watch(staffSalesTrackingProvider);

    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(staffSalesTrackingProvider),
      child: asyncTracking.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorStateView(
          error: e,
          onRetry: () => ref.invalidate(staffSalesTrackingProvider),
        ),
        data: (data) {
          final entries = data.entries
              .where((e) => e.value is num || e.value is String)
              .toList();
          if (entries.isEmpty) {
            return const EmptyStateView(
              title: 'No tracking data',
              subtitle: 'Sales pipeline metrics will appear here.',
              icon: Icons.bar_chart_outlined,
            );
          }
          return GridView.builder(
            padding: const EdgeInsets.all(16),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 1.3,
            ),
            itemCount: entries.length,
            itemBuilder: (context, idx) {
              final e = entries[idx];
              return KpiCard(
                label: e.key.replaceAll('_', ' ').toUpperCase(),
                value: e.value.toString(),
                icon: Icons.trending_up,
              );
            },
          );
        },
      ),
    );
  }
}

class StaffLeadDetailScreen extends ConsumerStatefulWidget {
  const StaffLeadDetailScreen({super.key, required this.leadId});

  final int leadId;

  @override
  ConsumerState<StaffLeadDetailScreen> createState() =>
      _StaffLeadDetailScreenState();
}

class _StaffLeadDetailScreenState extends ConsumerState<StaffLeadDetailScreen> {
  final _noteCtrl = TextEditingController();

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _addNote() async {
    final text = _noteCtrl.text.trim();
    if (text.isEmpty) return;
    try {
      await ref.read(staffRepositoryProvider).addLeadNote(widget.leadId, text);
      _noteCtrl.clear();
      ref.invalidate(staffLeadDetailProvider(widget.leadId));
    } catch (e) {
      if (mounted) showAppSnackBar(context, e.toString(), isError: true);
    }
  }

  Future<void> _scheduleFollowup() async {
    final titleCtrl = TextEditingController();
    DateTime pickedDate = DateTime.now().add(const Duration(days: 1));
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('Schedule Follow-Up'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                decoration: const InputDecoration(labelText: 'Title'),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () async {
                  final d = await showDatePicker(
                    context: ctx,
                    initialDate: pickedDate,
                    firstDate: DateTime.now(),
                    lastDate: DateTime(2030),
                  );
                  if (d != null) setLocal(() => pickedDate = d);
                },
                icon: const Icon(Icons.calendar_today),
                label: Text(formatDisplayDate(pickedDate.toIso8601String())),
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
                if (titleCtrl.text.trim().isEmpty) return;
                await ref.read(staffRepositoryProvider).scheduleLeadFollowup(
                      widget.leadId,
                      title: titleCtrl.text.trim(),
                      scheduledAt: pickedDate.toIso8601String(),
                    );
                if (ctx.mounted) Navigator.of(ctx).pop(true);
              },
              child: const Text('Schedule'),
            ),
          ],
        ),
      ),
    );
    if (saved == true) {
      ref.invalidate(staffLeadDetailProvider(widget.leadId));
      ref.invalidate(staffFollowupsCalendarProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    final asyncLead = ref.watch(staffLeadDetailProvider(widget.leadId));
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
      appBar: AppBar(title: const Text('Lead Detail')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _scheduleFollowup,
        icon: const Icon(Icons.event_available),
        label: const Text('Follow-Up'),
      ),
      body: asyncLead.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorStateView(
          error: e,
          onRetry: () => ref.invalidate(staffLeadDetailProvider(widget.leadId)),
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
                              .read(staffRepositoryProvider)
                              .updateLeadStatus(widget.leadId, v);
                          ref.invalidate(staffLeadDetailProvider(widget.leadId));
                          ref.invalidate(staffLeadsProvider);
                        },
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              const SectionHeader(title: 'Follow-Ups'),
              const SizedBox(height: 8),
              if (lead.followups.isEmpty)
                const Text(
                  'No follow-ups scheduled.',
                  style: TextStyle(color: AppColors.textMuted),
                )
              else
                ...lead.followups.map(
                  (f) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Card(
                      child: ListTile(
                        title: Text(f.title),
                        subtitle: Text(formatDisplayDateTime(f.scheduledAt)),
                        trailing: f.isCompleted
                            ? const StatusBadge(status: 'completed')
                            : TextButton(
                                onPressed: () async {
                                  await ref
                                      .read(staffRepositoryProvider)
                                      .completeLeadFollowup(widget.leadId, f.id);
                                  ref.invalidate(
                                    staffLeadDetailProvider(widget.leadId),
                                  );
                                },
                                child: const Text('Complete'),
                              ),
                      ),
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
                      decoration: const InputDecoration(hintText: 'Add a note...'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: _addNote,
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
                      subtitle: Text(
                        '${n.authorName ?? 'Staff'} • ${formatDisplayDateTime(n.createdAt)}',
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

