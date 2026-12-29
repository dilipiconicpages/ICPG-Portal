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

class AdminLeadsTrashScreen extends ConsumerStatefulWidget {
  const AdminLeadsTrashScreen({super.key});

  @override
  ConsumerState<AdminLeadsTrashScreen> createState() =>
      _AdminLeadsTrashScreenState();
}

class _AdminLeadsTrashScreenState extends ConsumerState<AdminLeadsTrashScreen> {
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
    final trashAsync = ref.watch(_adminLeadsTrashProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Lead Trash')),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(_adminLeadsTrashProvider),
        child: trashAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => ErrorStateView(
            error: e,
            onRetry: () => ref.invalidate(_adminLeadsTrashProvider),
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
                final matchEmail = (l.email ?? '').toLowerCase().contains(q);
                final matchComp = (l.company ?? '').toLowerCase().contains(q);
                if (!matchName && !matchEmail && !matchComp) return false;
              }
              return true;
            }).toList();

            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _searchCtrl,
                          onChanged: (v) => setState(() => _query = v.trim()),
                          decoration: const InputDecoration(
                            hintText: 'Search trashed leads...',
                            prefixIcon: Icon(Icons.search, size: 18),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 145,
                        child: AppPickerField<String>(
                          value: _statusFilter,
                          isDense: true,
                          options: const [
                            AppPickerOption(value: 'all', label: 'All Statuses'),
                            AppPickerOption(value: 'new', label: 'New'),
                            AppPickerOption(value: 'contacted', label: 'Called'),
                            AppPickerOption(
                              value: 'follow_up',
                              label: 'Called not picked',
                            ),
                            AppPickerOption(value: 'won', label: 'Won'),
                            AppPickerOption(value: 'lost', label: 'Dead'),
                          ],
                          onSelected: (v) => setState(() => _statusFilter = v),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: filtered.isEmpty
                      ? const EmptyStateView(
                          icon: Icons.delete_outline,
                          title: 'Trash is empty',
                          subtitle: 'Deleted leads will appear here.',
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.all(16),
                          itemCount: filtered.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final lead = filtered[index];
                            final contactLine = [lead.email, lead.company]
                                .where((e) => e != null && e.isNotEmpty)
                                .join(' • ');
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
                                            lead.name,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 15,
                                            ),
                                          ),
                                        ),
                                        StatusBadge(status: lead.status),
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
                                      mainAxisAlignment: MainAxisAlignment.end,
                                      children: [
                                        OutlinedButton.icon(
                                          style: OutlinedButton.styleFrom(
                                            minimumSize: const Size(0, 34),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 12,
                                            ),
                                          ),
                                          onPressed: () async {
                                            try {
                                              await ref
                                                  .read(adminRepositoryProvider)
                                                  .restoreLead(lead.id);
                                              ref.invalidate(
                                                _adminLeadsTrashProvider,
                                              );
                                              ref.invalidate(
                                                adminLeadsProvider,
                                              );
                                              if (context.mounted) {
                                                showAppSnackBar(
                                                  context,
                                                  'Lead restored.',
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
                                          icon: const Icon(
                                            Icons.restore,
                                            size: 16,
                                          ),
                                          label: const Text('Restore'),
                                        ),
                                        const SizedBox(width: 8),
                                        FilledButton.tonalIcon(
                                          style: FilledButton.styleFrom(
                                            minimumSize: const Size(0, 34),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 12,
                                            ),
                                            backgroundColor: AppColors.danger
                                                .withValues(alpha: 0.1),
                                            foregroundColor: AppColors.danger,
                                          ),
                                          onPressed: () async {
                                            final confirm =
                                                await showDialog<bool>(
                                              context: context,
                                              builder: (ctx) => AlertDialog(
                                                title: const Text(
                                                  'Delete Permanently',
                                                ),
                                                content: Text(
                                                  'Permanently delete "${lead.name}"? This cannot be undone.',
                                                ),
                                                actions: [
                                                  TextButton(
                                                    onPressed: () =>
                                                        Navigator.pop(
                                                      ctx,
                                                      false,
                                                    ),
                                                    child: const Text('Cancel'),
                                                  ),
                                                  FilledButton(
                                                    onPressed: () =>
                                                        Navigator.pop(
                                                      ctx,
                                                      true,
                                                    ),
                                                    style:
                                                        FilledButton.styleFrom(
                                                      backgroundColor:
                                                          AppColors.danger,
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
                                              ref.invalidate(
                                                _adminLeadsTrashProvider,
                                              );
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
                                          icon: const Icon(
                                            Icons.delete_forever_outlined,
                                            size: 16,
                                          ),
                                          label: const Text('Delete forever'),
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
      floatingActionButton: Padding(
        padding: const EdgeInsets.only(bottom: 28),
        child: FloatingActionButton.extended(
          onPressed: () => _showCreateSegmentDialog(context, ref),
          icon: const Icon(Icons.add),
          label: const Text('New Segment'),
        ),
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
              return EmptyStateView(
                icon: Icons.filter_alt_outlined,
                title: 'No segments yet',
                subtitle: 'Create saved lead filters for campaigns.',
                actionLabel: 'New Segment',
                onAction: () => _showCreateSegmentDialog(context, ref),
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
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => const AdminCreateLeadSegmentScreen(),
      ),
    );
    if (created == true) {
      ref.invalidate(_adminLeadSegmentsProvider);
      if (context.mounted) showAppSnackBar(context, 'Segment created.');
    }
  }
}

class _SegmentRuleDraft {
  _SegmentRuleDraft({
    this.field = 'status',
    this.operator = 'in',
    Set<String>? values,
    String textValue = '',
  })  : values = values ?? {'new'},
        textCtrl = TextEditingController(text: textValue);

  String field;
  String operator;
  final Set<String> values;
  final TextEditingController textCtrl;

  void dispose() => textCtrl.dispose();
}

class AdminCreateLeadSegmentScreen extends ConsumerStatefulWidget {
  const AdminCreateLeadSegmentScreen({super.key});

  @override
  ConsumerState<AdminCreateLeadSegmentScreen> createState() =>
      _AdminCreateLeadSegmentScreenState();
}

class _AdminCreateLeadSegmentScreenState
    extends ConsumerState<AdminCreateLeadSegmentScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _forCtrl = TextEditingController();
  bool _isShared = false;
  final List<List<_SegmentRuleDraft>> _groups = [
    [_SegmentRuleDraft()],
  ];
  bool _saving = false;
  String? _error;

  static const _statusOptions = [
    ('new', 'New'),
    ('contacted', 'Called'),
    ('follow_up', 'Called not picked'),
    ('interested', 'Zoom meet done'),
    ('qualified', 'Quotation provided'),
    ('converted', 'Converted'),
    ('won', 'Won'),
    ('lost', 'Dead'),
  ];

  static const _sourceOptions = [
    ('instagram', 'Instagram'),
    ('facebook', 'Facebook'),
    ('website', 'Website'),
    ('referral', 'Referral'),
    ('linkedin', 'LinkedIn'),
    ('other', 'Other'),
  ];

  static const _fieldOptions = [
    AppPickerOption(value: 'status', label: 'Lead status', subtitle: 'Lead'),
    AppPickerOption(value: 'source', label: 'Lead source', subtitle: 'Lead'),
    AppPickerOption(value: 'assigned_to', label: 'Assigned to', subtitle: 'Lead'),
    AppPickerOption(value: 'created_by', label: 'Created by', subtitle: 'Lead'),
    AppPickerOption(value: 'company', label: 'Company', subtitle: 'Lead'),
    AppPickerOption(value: 'created_at', label: 'Added on', subtitle: 'Lead'),
    AppPickerOption(
      value: 'has_phone',
      label: 'Has a phone number',
      subtitle: 'Lead',
    ),
    AppPickerOption(
      value: 'has_email',
      label: 'Has an email address',
      subtitle: 'Lead',
    ),
    AppPickerOption(
      value: 'days_since_activity',
      label: 'Days since any activity',
      subtitle: 'Activity',
    ),
    AppPickerOption(
      value: 'days_since_note',
      label: 'Days since a note',
      subtitle: 'Activity',
    ),
    AppPickerOption(
      value: 'status_changed_to',
      label: 'Status changed to',
      subtitle: 'Activity',
    ),
    AppPickerOption(
      value: 'has_pending_followup',
      label: 'Has a pending follow-up',
      subtitle: 'Follow-up',
    ),
    AppPickerOption(
      value: 'followup_due_within',
      label: 'Next follow-up due within',
      subtitle: 'Follow-up',
    ),
    AppPickerOption(
      value: 'followup_overdue_days',
      label: 'Follow-up overdue by at least',
      subtitle: 'Follow-up',
    ),
    AppPickerOption(
      value: 'no_followup_in_days',
      label: 'No follow-up in the last',
      subtitle: 'Follow-up',
    ),
    AppPickerOption(
      value: 'followup_type',
      label: 'Follow-up type',
      subtitle: 'Follow-up',
    ),
    AppPickerOption(
      value: 'followup_status',
      label: 'Follow-up status',
      subtitle: 'Follow-up',
    ),
  ];

  static const _followupTypeOptions = [
    ('call', 'Call'),
    ('meeting', 'Meeting'),
    ('email', 'Email'),
    ('whatsapp', 'WhatsApp'),
    ('other', 'Other'),
  ];

  static const _followupStatusOptions = [
    ('pending', 'Pending'),
    ('completed', 'Completed'),
    ('cancelled', 'Cancelled'),
  ];

  @override
  void dispose() {
    _nameCtrl.dispose();
    _forCtrl.dispose();
    for (final g in _groups) {
      for (final r in g) {
        r.dispose();
      }
    }
    super.dispose();
  }

  bool _isMultiChoiceField(String f) => const {
        'status',
        'status_changed_to',
        'source',
        'followup_type',
        'followup_status',
      }.contains(f);

  bool _isBoolField(String f) => const {
        'has_phone',
        'has_email',
        'has_pending_followup',
      }.contains(f);

  bool _isNumberField(String f) => const {
        'days_since_activity',
        'days_since_note',
        'followup_due_within',
        'followup_overdue_days',
        'no_followup_in_days',
      }.contains(f);

  List<(String, String)> _choicesFor(String f) {
    switch (f) {
      case 'source':
        return _sourceOptions;
      case 'followup_type':
        return _followupTypeOptions;
      case 'followup_status':
        return _followupStatusOptions;
      default:
        return _statusOptions;
    }
  }

  List<AppPickerOption<String>> _operatorsFor(String f) {
    if (_isMultiChoiceField(f)) {
      return const [
        AppPickerOption(value: 'in', label: 'is one of'),
        AppPickerOption(value: 'not_in', label: 'is not one of'),
        AppPickerOption(value: 'eq', label: 'is'),
        AppPickerOption(value: 'neq', label: 'is not'),
      ];
    }
    if (_isBoolField(f)) {
      return const [
        AppPickerOption(value: 'eq', label: 'is'),
      ];
    }
    if (_isNumberField(f)) {
      return const [
        AppPickerOption(value: 'gte', label: 'at least'),
        AppPickerOption(value: 'lte', label: 'at most'),
        AppPickerOption(value: 'eq', label: 'equals'),
      ];
    }
    return const [
      AppPickerOption(value: 'contains', label: 'contains'),
      AppPickerOption(value: 'eq', label: 'equals'),
      AppPickerOption(value: 'neq', label: 'does not equal'),
    ];
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    for (final group in _groups) {
      for (final rule in group) {
        if (_isMultiChoiceField(rule.field) && rule.values.isEmpty) {
          setState(() => _error = 'Each rule must have at least one value.');
          return;
        }
        if (!_isMultiChoiceField(rule.field) &&
            !_isBoolField(rule.field) &&
            rule.textCtrl.text.trim().isEmpty) {
          setState(() => _error = 'Each rule must have a value.');
          return;
        }
      }
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(adminRepositoryProvider).createLeadSegment({
        'name': _nameCtrl.text.trim(),
        'description': _forCtrl.text.trim(),
        'is_shared': _isShared,
        'rules': {
          'groups': _groups
              .map(
                (g) => g.map((r) {
                  dynamic val;
                  if (_isMultiChoiceField(r.field)) {
                    val = (r.operator == 'eq' || r.operator == 'neq')
                        ? r.values.first
                        : r.values.toList();
                  } else if (_isBoolField(r.field)) {
                    val = r.values.contains('true');
                  } else if (_isNumberField(r.field)) {
                    val = int.tryParse(r.textCtrl.text.trim()) ??
                        r.textCtrl.text.trim();
                  } else {
                    val = r.textCtrl.text.trim();
                  }
                  return {
                    'field': r.field,
                    'operator': r.operator,
                    'value': val,
                  };
                }).toList(),
              )
              .toList(),
        },
      });
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('New lead segment')),
      bottomNavigationBar: StickyFormBottomBar(
        submitLabel: 'Save segment',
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
                      decoration: InputDecoration(
                        labelText: 'Name *',
                        hintText: 'Interested — needs a second call',
                        hintStyle: TextStyle(
                          color: AppColors.textMuted.withValues(alpha: 0.55),
                        ),
                        floatingLabelBehavior: FloatingLabelBehavior.always,
                      ),
                      validator: (v) =>
                          (v == null || v.trim().isEmpty) ? 'Required' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _forCtrl,
                      decoration: InputDecoration(
                        labelText: 'What it is for',
                        hintText: 'Monday morning calling list',
                        hintStyle: TextStyle(
                          color: AppColors.textMuted.withValues(alpha: 0.55),
                        ),
                        floatingLabelBehavior: FloatingLabelBehavior.always,
                      ),
                    ),
                    const SizedBox(height: 8),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      value: _isShared,
                      onChanged: (v) => setState(() => _isShared = v ?? false),
                      title: const Text(
                        'Share with the sales team',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                      subtitle: const Text(
                        'Others can use this filter, but each of them only ever sees their own leads inside it.',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textMuted,
                        ),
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
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Rules',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => setState(
                            () => _groups.add([_SegmentRuleDraft()]),
                          ),
                          icon: const Icon(Icons.add, size: 16),
                          label: const Text('OR group'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Rules inside a group all have to match. A lead is in the segment when any one group matches.',
                      style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                    ),
                    const SizedBox(height: 12),
                    ...List.generate(_groups.length, (gIdx) {
                      final group = _groups[gIdx];
                      return Container(
                        margin: EdgeInsets.only(
                          bottom: gIdx == _groups.length - 1 ? 0 : 12,
                        ),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          border: Border.all(color: AppColors.border),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                const Text(
                                  'MATCH',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textMuted,
                                  ),
                                ),
                                const Spacer(),
                                OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    minimumSize: const Size(0, 32),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                    ),
                                  ),
                                  onPressed: () => setState(
                                    () => group.add(_SegmentRuleDraft()),
                                  ),
                                  icon: const Icon(Icons.add, size: 14),
                                  label: const Text('rule'),
                                ),
                                if (_groups.length > 1) ...[
                                  const SizedBox(width: 4),
                                  IconButton(
                                    icon: const Icon(
                                      Icons.delete_outline,
                                      size: 18,
                                      color: AppColors.danger,
                                    ),
                                    onPressed: () => setState(
                                      () => _groups.removeAt(gIdx),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 8),
                            ...List.generate(group.length, (rIdx) {
                              final rule = group[rIdx];
                              final opList = _operatorsFor(rule.field);
                              return Container(
                                margin: EdgeInsets.only(
                                  bottom: rIdx == group.length - 1 ? 0 : 10,
                                ),
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: AppColors.surfaceMuted,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          flex: 6,
                                          child: AppPickerField<String>(
                                            value: rule.field,
                                            isDense: true,
                                            searchable: true,
                                            searchHint: 'Search rule field...',
                                            labelText: 'When',
                                            options: _fieldOptions,
                                            onSelected: (v) {
                                              setState(() {
                                                rule.field = v;
                                                final ops = _operatorsFor(v);
                                                rule.operator = ops.first.value;
                                                rule.values.clear();
                                                rule.textCtrl.clear();
                                                if (_isMultiChoiceField(v)) {
                                                  rule.values.add(
                                                    _choicesFor(v).first.$1,
                                                  );
                                                } else if (_isBoolField(v)) {
                                                  rule.values.add('true');
                                                }
                                              });
                                            },
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          flex: 5,
                                          child: AppPickerField<String>(
                                            value: opList.any(
                                                    (o) => o.value == rule.operator)
                                                ? rule.operator
                                                : opList.first.value,
                                            isDense: true,
                                            labelText: 'Condition',
                                            options: opList,
                                            onSelected: (v) => setState(
                                              () => rule.operator = v,
                                            ),
                                          ),
                                        ),
                                        if (group.length > 1)
                                          IconButton(
                                            icon: const Icon(
                                              Icons.close,
                                              size: 18,
                                            ),
                                            onPressed: () {
                                              setState(() {
                                                group.removeAt(rIdx).dispose();
                                              });
                                            },
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    if (_isMultiChoiceField(rule.field))
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 6,
                                        children:
                                            _choicesFor(rule.field).map((o) {
                                          final selected =
                                              rule.values.contains(o.$1);
                                          return FilterChip(
                                            materialTapTargetSize:
                                                MaterialTapTargetSize
                                                    .shrinkWrap,
                                            visualDensity:
                                                VisualDensity.compact,
                                            label: Text(o.$2),
                                            selected: selected,
                                            onSelected: (v) {
                                              setState(() {
                                                if (v) {
                                                  rule.values.add(o.$1);
                                                } else {
                                                  rule.values.remove(o.$1);
                                                }
                                              });
                                            },
                                          );
                                        }).toList(),
                                      )
                                    else if (_isBoolField(rule.field))
                                      Wrap(
                                        spacing: 8,
                                        children: [
                                          ChoiceChip(
                                            materialTapTargetSize:
                                                MaterialTapTargetSize
                                                    .shrinkWrap,
                                            visualDensity:
                                                VisualDensity.compact,
                                            label: const Text('Yes'),
                                            selected:
                                                rule.values.contains('true'),
                                            onSelected: (_) => setState(() {
                                              rule.values
                                                ..clear()
                                                ..add('true');
                                            }),
                                          ),
                                          ChoiceChip(
                                            materialTapTargetSize:
                                                MaterialTapTargetSize
                                                    .shrinkWrap,
                                            visualDensity:
                                                VisualDensity.compact,
                                            label: const Text('No'),
                                            selected:
                                                rule.values.contains('false'),
                                            onSelected: (_) => setState(() {
                                              rule.values
                                                ..clear()
                                                ..add('false');
                                            }),
                                          ),
                                        ],
                                      )
                                    else
                                      TextField(
                                        controller: rule.textCtrl,
                                        keyboardType: _isNumberField(rule.field)
                                            ? TextInputType.number
                                            : TextInputType.text,
                                        decoration: InputDecoration(
                                          isDense: true,
                                          hintText: _isNumberField(rule.field)
                                              ? 'Enter days (e.g. 7)'
                                              : (rule.field == 'created_at'
                                                  ? 'YYYY-MM-DD'
                                                  : 'Enter value...'),
                                        ),
                                      ),
                                  ],
                                ),
                              );
                            }),
                          ],
                        ),
                      );
                    }),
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

