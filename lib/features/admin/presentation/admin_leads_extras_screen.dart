import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../staff/domain/staff_models.dart';
import '../data/admin_repository.dart';
import 'admin_crm_screen.dart';

final _adminLeadsTrashProvider =
    FutureProvider.autoDispose<List<LeadModel>>((ref) {
  return ref.watch(adminRepositoryProvider).getLeadsTrash();
});

final _adminFollowupsProvider =
    FutureProvider.autoDispose<Map<String, dynamic>>((ref) {
  return ref.watch(adminRepositoryProvider).getFollowups();
});

final _adminLeadSegmentsProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) {
  return ref.watch(adminRepositoryProvider).getLeadSegments();
});

class AdminLeadsTrashScreen extends ConsumerWidget {
  const AdminLeadsTrashScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trashAsync = ref.watch(_adminLeadsTrashProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Leads Trash')),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(_adminLeadsTrashProvider),
        child: trashAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => ErrorStateView(
            error: e,
            onRetry: () => ref.invalidate(_adminLeadsTrashProvider),
          ),
          data: (leads) {
            if (leads.isEmpty) {
              return const EmptyStateView(
                icon: Icons.delete_outline,
                title: 'Trash is empty',
                subtitle: 'Deleted leads will appear here.',
              );
            }
            return ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: leads.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final lead = leads[index];
                return Card(
                  child: ListTile(
                    title: Text(
                      lead.name,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      [
                        if (lead.company != null) lead.company!,
                        if (lead.email != null) lead.email!,
                        lead.status.toUpperCase(),
                      ].join(' • '),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Restore',
                          icon: const Icon(
                            Icons.restore_from_trash,
                            color: AppColors.success,
                          ),
                          onPressed: () async {
                            try {
                              await ref
                                  .read(adminRepositoryProvider)
                                  .restoreLead(lead.id);
                              ref.invalidate(_adminLeadsTrashProvider);
                              ref.invalidate(adminLeadsProvider);
                              if (context.mounted) {
                                showAppSnackBar(context, 'Lead restored.');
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
                        IconButton(
                          tooltip: 'Delete Permanently',
                          icon: const Icon(
                            Icons.delete_forever_outlined,
                            color: AppColors.danger,
                          ),
                          onPressed: () async {
                            final confirm = await showDialog<bool>(
                              context: context,
                              builder: (ctx) => AlertDialog(
                                title: const Text('Delete Permanently'),
                                content: Text(
                                  'Permanently delete "${lead.name}"? This cannot be undone.',
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(ctx, false),
                                    child: const Text('Cancel'),
                                  ),
                                  FilledButton(
                                    onPressed: () => Navigator.pop(ctx, true),
                                    style: FilledButton.styleFrom(
                                      backgroundColor: AppColors.danger,
                                    ),
                                    child: const Text('Delete'),
                                  ),
                                ],
                              ),
                            );
                            if (confirm != true) return;
                            try {
                              await ref
                                  .read(adminRepositoryProvider)
                                  .forceDeleteLead(lead.id);
                              ref.invalidate(_adminLeadsTrashProvider);
                              if (context.mounted) {
                                showAppSnackBar(
                                  context,
                                  'Lead permanently deleted.',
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
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class AdminFollowupsCalendarScreen extends ConsumerWidget {
  const AdminFollowupsCalendarScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncData = ref.watch(_adminFollowupsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Follow-ups Calendar')),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(_adminFollowupsProvider),
        child: asyncData.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => ErrorStateView(
            error: e,
            onRetry: () => ref.invalidate(_adminFollowupsProvider),
          ),
          data: (data) {
            final overdueCount = (data['overdueCount'] as num?)?.toInt() ?? 0;
            final dueToday = (data['dueToday'] as List?)
                    ?.whereType<Map>()
                    .map((e) => Map<String, dynamic>.from(e))
                    .toList() ??
                const <Map<String, dynamic>>[];
            final upcoming = (data['upcomingFollowups'] as List?)
                    ?.whereType<Map>()
                    .map((e) => Map<String, dynamic>.from(e))
                    .toList() ??
                const <Map<String, dynamic>>[];

            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (overdueCount > 0)
                  Card(
                    color: AppColors.danger.withValues(alpha: 0.08),
                    child: ListTile(
                      leading: const Icon(
                        Icons.warning_amber_rounded,
                        color: AppColors.danger,
                      ),
                      title: Text(
                        '$overdueCount overdue follow-up(s)',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.danger,
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
                const SectionHeader(title: 'Due Today'),
                const SizedBox(height: 8),
                if (dueToday.isEmpty)
                  const Text(
                    'No follow-ups due today.',
                    style: TextStyle(color: AppColors.textMuted),
                  )
                else
                  ...dueToday.map((f) => _FollowupTile(item: f)),
                const SizedBox(height: 16),
                const SectionHeader(title: 'Upcoming Follow-ups'),
                const SizedBox(height: 8),
                if (upcoming.isEmpty)
                  const Text(
                    'No upcoming follow-ups.',
                    style: TextStyle(color: AppColors.textMuted),
                  )
                else
                  ...upcoming.map((f) => _FollowupTile(item: f)),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _FollowupTile extends StatelessWidget {
  const _FollowupTile({required this.item});

  final Map<String, dynamic> item;

  @override
  Widget build(BuildContext context) {
    final leadId = (item['lead_id'] as num?)?.toInt();
    final leadName = (item['lead_name'] ?? 'Lead').toString();
    final type = (item['followup_type'] ?? 'call').toString().toUpperCase();
    final dateLabel =
        (item['date_label'] ?? item['followup_date'] ?? '').toString();

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Card(
        child: ListTile(
          leading: const CircleAvatar(
            backgroundColor: AppColors.surfaceMuted,
            child: Icon(Icons.event_note_outlined, color: AppColors.primary),
          ),
          title: Text(
            leadName,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          subtitle: Text('$type • $dateLabel'),
          trailing: leadId != null ? const Icon(Icons.chevron_right) : null,
          onTap: leadId == null
              ? null
              : () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => AdminLeadDetailScreen(leadId: leadId),
                    ),
                  ),
        ),
      ),
    );
  }
}

class AdminLeadSegmentsScreen extends ConsumerWidget {
  const AdminLeadSegmentsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final segmentsAsync = ref.watch(_adminLeadSegmentsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Lead Segments')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showCreateSegmentDialog(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('New Segment'),
      ),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(_adminLeadSegmentsProvider),
        child: segmentsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => ErrorStateView(
            error: e,
            onRetry: () => ref.invalidate(_adminLeadSegmentsProvider),
          ),
          data: (segments) {
            if (segments.isEmpty) {
              return const EmptyStateView(
                icon: Icons.filter_alt_outlined,
                title: 'No segments yet',
                subtitle: 'Create saved lead filters for campaigns.',
              );
            }
            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
              itemCount: segments.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final seg = segments[index];
                final id = (seg['id'] as num?)?.toInt() ?? 0;
                final name = (seg['name'] ?? 'Segment').toString();
                final desc = (seg['description'] ?? '').toString();
                return Card(
                  child: ListTile(
                    title: Text(
                      name,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: desc.isNotEmpty ? Text(desc) : null,
                    trailing: IconButton(
                      icon: const Icon(
                        Icons.delete_outline,
                        color: AppColors.danger,
                      ),
                      onPressed: () async {
                        try {
                          await ref
                              .read(adminRepositoryProvider)
                              .deleteLeadSegment(id);
                          ref.invalidate(_adminLeadSegmentsProvider);
                          if (context.mounted) {
                            showAppSnackBar(context, 'Segment deleted.');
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
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }

  Future<void> _showCreateSegmentDialog(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final nameCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    String status = 'new';

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('New Lead Segment'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Segment Name'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: descCtrl,
                decoration: const InputDecoration(labelText: 'Description'),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                value: status,
                decoration: const InputDecoration(labelText: 'Lead Status'),
                items: const [
                  'new',
                  'contacted',
                  'follow_up',
                  'interested',
                  'qualified',
                  'converted',
                  'won',
                  'lost',
                ]
                    .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => status = v);
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Create'),
            ),
          ],
        ),
      ),
    );

    final name = nameCtrl.text.trim();
    final desc = descCtrl.text.trim();
    Future.delayed(const Duration(milliseconds: 300), () {
      nameCtrl.dispose();
      descCtrl.dispose();
    });

    if (ok != true || name.isEmpty) return;
    try {
      await ref.read(adminRepositoryProvider).createLeadSegment({
        'name': name,
        'description': desc,
        'is_shared': false,
        'rules': {
          'groups': [
            [
              {
                'field': 'status',
                'operator': 'in',
                'value': [status],
              },
            ],
          ],
        },
      });
      ref.invalidate(_adminLeadSegmentsProvider);
      if (context.mounted) showAppSnackBar(context, 'Segment created.');
    } catch (e) {
      if (context.mounted) showAppSnackBar(context, e.toString(), isError: true);
    }
  }
}

