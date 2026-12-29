import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/env.dart';
import '../../../core/network/api_response.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../auth/presentation/auth_provider.dart';
import '../data/staff_repository.dart';
import '../domain/staff_models.dart';
import 'staff_team_screen.dart';

final staffTasksProvider = FutureProvider.family<List<TaskModel>,
    ({String? status, String? view})>((ref, params) {
  return ref
      .watch(staffRepositoryProvider)
      .getTasks(status: params.status, view: params.view);
});

final staffTasksStatsProvider = FutureProvider<Map<String, dynamic>>((ref) {
  return ref.watch(staffRepositoryProvider).getTasksStats();
});

final _staffTaskDelegatesProvider =
    FutureProvider.autoDispose<List<TeamMemberModel>>((ref) {
  return ref.watch(staffRepositoryProvider).getTaskDelegates();
});

final staffTaskDetailProvider =
    FutureProvider.family<TaskModel, int>((ref, id) {
  return ref.watch(staffRepositoryProvider).getTask(id);
});

class StaffTasksListView extends ConsumerStatefulWidget {
  const StaffTasksListView({super.key});

  @override
  ConsumerState<StaffTasksListView> createState() => _StaffTasksListViewState();
}

class _StaffTasksListViewState extends ConsumerState<StaffTasksListView> {
  String? _selectedStatus;
  String _selectedView = 'my_tasks';
  final _searchCtrl = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  static const _views = <(String, String)>[
    ('my_tasks', 'My Tasks'),
    ('created_by_me', 'Created by Me'),
    ('team_tasks', 'Team Tasks'),
    ('overdue', 'Overdue'),
    ('completed_today', 'Completed Today'),
  ];

  static const _statuses = <String?>[
    null,
    'open',
    'in_progress',
    'rework',
    'blocked',
    'on_hold',
    'in_review',
    'completed',
    'cancelled',
  ];

  Future<void> _showDelegateSheet(BuildContext context, TaskModel task) async {
    final searchCtrl = TextEditingController();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Consumer(
        builder: (ctx, modalRef, _) => StatefulBuilder(
          builder: (ctx, setPickState) {
            final currentUser = modalRef.read(authProvider).user;
            final canDelegateUp =
                currentUser != null && (currentUser.isManager || currentUser.isAdmin);
            final members = modalRef
                .watch(_staffTaskDelegatesProvider)
                .maybeWhen(
                  data: (m) => canDelegateUp
                      ? m
                      : m
                          .where(
                            (tm) =>
                                !(tm.designation ?? '')
                                    .toLowerCase()
                                    .contains('manager') &&
                                !(tm.designation ?? '')
                                    .toLowerCase()
                                    .contains('admin'),
                          )
                          .toList(),
                  orElse: () => const [],
                );
            final q = searchCtrl.text.trim().toLowerCase();
            final filtered = q.isEmpty
                ? members
                : members
                    .where(
                      (m) =>
                          m.name.toLowerCase().contains(q) ||
                          (m.department ?? '').toLowerCase().contains(q),
                    )
                    .toList();
            return SizedBox(
              height: MediaQuery.of(ctx).size.height * 0.55,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                    child: TextField(
                      controller: searchCtrl,
                      onChanged: (_) => setPickState(() {}),
                      decoration: const InputDecoration(
                        hintText: 'Delegate task to...',
                        prefixIcon: Icon(Icons.search, size: 18),
                        isDense: true,
                      ),
                    ),
                  ),
                  Expanded(
                    child: ListView(
                      children: filtered.map((m) {
                        final String initials = m.name
                            .toString()
                            .trim()
                            .split(' ')
                            .where((String w) => w.isNotEmpty)
                            .take(2)
                            .map((String w) => w[0].toUpperCase())
                            .join();
                        return ListTile(
                          leading: CircleAvatar(
                            radius: 16,
                            backgroundImage: (m.avatar != null &&
                                    m.avatar.toString().isNotEmpty)
                                ? CachedNetworkImageProvider(
                                    Env.resolveUrl(m.avatar.toString()),
                                  )
                                : null,
                            child: (m.avatar != null &&
                                    m.avatar.toString().isNotEmpty)
                                ? null
                                : Text(
                                    initials.isEmpty ? 'U' : initials,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                          ),
                          title: Text(m.name),
                          subtitle: (m.department ?? '').isNotEmpty
                              ? Text(m.department!)
                              : null,
                          onTap: () async {
                            Navigator.pop(ctx);
                            try {
                              await ref
                                  .read(staffRepositoryProvider)
                                  .delegateTask(task.id, m.id);
                              ref.invalidate(staffTaskDetailProvider(task.id));
                              if (mounted) {
                                showAppSnackBar(
                                  this.context,
                                  'Delegated to ${m.name}.',
                                );
                              }
                            } catch (e) {
                              if (mounted) {
                                showAppSnackBar(
                                  this.context,
                                  e.toString(),
                                  isError: true,
                                );
                              }
                            }
                          },
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _showEditTaskSheet(BuildContext context, TaskModel task) async {
    final titleCtrl = TextEditingController(text: task.title);
    final descCtrl = TextEditingController(text: task.description ?? '');
    String priority = ['low', 'medium', 'high', 'urgent'].contains(task.priority)
        ? task.priority
        : 'medium';
    String status = task.status;
    DateTime? dueDate =
        task.dueDate != null ? DateTime.tryParse(task.dueDate!)?.toLocal() : null;
    bool saving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            16,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Edit Task',
                  style: Theme.of(ctx)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(labelText: 'Title'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: descCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'Description'),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: AppPickerField<String>(
                        value: priority,
                        labelText: 'Priority',
                        options: const [
                          AppPickerOption(value: 'low', label: 'LOW'),
                          AppPickerOption(value: 'medium', label: 'MEDIUM'),
                          AppPickerOption(value: 'high', label: 'HIGH'),
                          AppPickerOption(value: 'urgent', label: 'URGENT'),
                        ],
                        onSelected: (v) => setSheetState(() => priority = v),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: AppPickerField<String>(
                        value: status,
                        labelText: 'Status',
                        options: const [
                          AppPickerOption(value: 'open', label: 'OPEN'),
                          AppPickerOption(
                            value: 'in_progress',
                            label: 'IN PROGRESS',
                          ),
                          AppPickerOption(value: 'rework', label: 'REWORK'),
                          AppPickerOption(value: 'blocked', label: 'BLOCKED'),
                          AppPickerOption(value: 'on_hold', label: 'ON HOLD'),
                          AppPickerOption(
                            value: 'in_review',
                            label: 'IN REVIEW',
                          ),
                          AppPickerOption(
                            value: 'completed',
                            label: 'COMPLETED',
                          ),
                          AppPickerOption(
                            value: 'cancelled',
                            label: 'CANCELLED',
                          ),
                        ],
                        onSelected: (v) => setSheetState(() => status = v),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                InkWell(
                  onTap: () async {
                    final now = DateTime.now();
                    final picked = await showDatePicker(
                      context: ctx,
                      initialDate: dueDate ?? now,
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2035),
                    );
                    if (picked != null) {
                      setSheetState(() => dueDate = picked);
                    }
                  },
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Due Date',
                      suffixIcon: Icon(Icons.calendar_today_outlined, size: 18),
                    ),
                    child: Text(
                      dueDate != null
                          ? '${dueDate!.year}-${dueDate!.month.toString().padLeft(2, '0')}-${dueDate!.day.toString().padLeft(2, '0')}'
                          : 'Not set',
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: saving
                      ? null
                      : () async {
                          final newTitle = titleCtrl.text.trim();
                          if (newTitle.isEmpty) return;
                          setSheetState(() => saving = true);
                          try {
                            await ref.read(staffRepositoryProvider).updateTask(
                              task.id,
                              {
                                'title': newTitle,
                                'description': descCtrl.text.trim(),
                                'priority': priority,
                                'status': status,
                                if (dueDate != null)
                                  'due_date':
                                      '${dueDate!.year}-${dueDate!.month.toString().padLeft(2, '0')}-${dueDate!.day.toString().padLeft(2, '0')}',
                              },
                            );
                            ref.invalidate(staffTaskDetailProvider(task.id));
                            if (ctx.mounted) Navigator.pop(ctx);
                            if (mounted) {
                              showAppSnackBar(this.context, 'Task updated.');
                            }
                          } catch (e) {
                            setSheetState(() => saving = false);
                            if (mounted) {
                              showAppSnackBar(
                                this.context,
                                e.toString(),
                                isError: true,
                              );
                            }
                          }
                        },
                  child: Text(saving ? 'Saving...' : 'Save Changes'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;
    final desig = (user?.designation ?? '').toLowerCase();
    final hasTeamData = ref
        .watch(staffTasksProvider((status: null, view: 'team_tasks')))
        .maybeWhen(data: (t) => t.isNotEmpty, orElse: () => false);
    final canViewTeamTasks = user != null &&
        (user.isManager ||
            user.isAdmin ||
            user.role.toLowerCase() == 'manager' ||
            desig.contains('manager') ||
            desig.contains('lead') ||
            desig.contains('head') ||
            user.permissions.any(
              (p) =>
                  p.toLowerCase().contains('team') ||
                  p.toLowerCase().contains('manager'),
            ) ||
            hasTeamData);
    final visibleViews = _views
        .where((v) => v.$1 != 'team_tasks' || canViewTeamTasks)
        .toList();
    final activeView =
        visibleViews.any((v) => v.$1 == _selectedView) ? _selectedView : 'my_tasks';
    final queryKey = (status: _selectedStatus, view: activeView);
    final asyncTasks = ref.watch(staffTasksProvider(queryKey));
    final asyncStats = ref.watch(staffTasksStatsProvider);

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(staffTasksProvider(queryKey));
        ref.invalidate(staffTasksStatsProvider);
      },
      child: Column(
        children: [
          asyncStats.maybeWhen(
            data: (stats) {
              final entries = stats.entries
                  .where((e) => e.value is num || e.value is String)
                  .toList();
              if (entries.isEmpty) return const SizedBox.shrink();
              return SizedBox(
                height: 88,
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  scrollDirection: Axis.horizontal,
                  itemCount: entries.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 10),
                  itemBuilder: (context, idx) {
                    final e = entries[idx];
                    final label = e.key.replaceAll('_', ' ').toUpperCase();
                    return Container(
                      width: 148,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textMuted,
                              letterSpacing: 0.4,
                            ),
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                e.value.toString(),
                                style: const TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.textPrimary,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.info.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: const Text(
                                  'This month',
                                  style: TextStyle(
                                    fontSize: 9,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.info,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
              );
            },
            orElse: () => const SizedBox.shrink(),
          ),
          SizedBox(
            height: 48,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              scrollDirection: Axis.horizontal,
              itemCount: visibleViews.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, idx) {
                final (key, label) = visibleViews[idx];
                final selected = activeView == key;
                return GestureDetector(
                  onTap: () => setState(() {
                    _selectedView = key;
                    if (key == 'overdue' || key == 'completed_today') {
                      _selectedStatus = null;
                    }
                  }),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: selected
                          ? const Color(0xFF0F172A)
                          : AppColors.surface,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: selected
                            ? const Color(0xFF0F172A)
                            : AppColors.border,
                      ),
                    ),
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: selected ? Colors.white : AppColors.textSecondary,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: (v) => setState(() => _searchQuery = v.trim()),
                    decoration: InputDecoration(
                      hintText: 'Search task ID, title, project...',
                      prefixIcon: const Icon(Icons.search, size: 18),
                      suffixIcon: _searchQuery.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear, size: 16),
                              onPressed: () {
                                _searchCtrl.clear();
                                setState(() => _searchQuery = '');
                              },
                            )
                          : null,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  decoration: BoxDecoration(
                    color: _selectedStatus != null
                        ? AppColors.primary.withValues(alpha: 0.1)
                        : AppColors.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _selectedStatus != null
                          ? AppColors.primary
                          : AppColors.border,
                    ),
                  ),
                  child: IconButton(
                    tooltip: 'Filter by status',
                    icon: Icon(
                      Icons.tune,
                      size: 18,
                      color: _selectedStatus != null
                          ? AppColors.primary
                          : AppColors.textSecondary,
                    ),
                    onPressed: () async {
                      final picked = await showModalBottomSheet<String?>(
                        context: context,
                        builder: (ctx) => SafeArea(
                          child: ListView(
                            shrinkWrap: true,
                            children: _statuses
                                .map(
                                  (s) => ListTile(
                                    title: Text(
                                      s == null
                                          ? 'All Statuses'
                                          : s.replaceAll('_', ' ').toUpperCase(),
                                    ),
                                    trailing: _selectedStatus == s
                                        ? const Icon(
                                            Icons.check,
                                            color: AppColors.primary,
                                          )
                                        : null,
                                    onTap: () => Navigator.pop(ctx, s),
                                  ),
                                )
                                .toList(),
                          ),
                        ),
                      );
                      if (mounted && picked != _selectedStatus) {
                        setState(() => _selectedStatus = picked);
                      }
                    },
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: asyncTasks.when(
              loading: () => const SkeletonListView(),
              error: (e, _) => ErrorStateView(
                error: e,
                onRetry: () => ref.invalidate(staffTasksProvider(queryKey)),
              ),
              data: (rawTasks) {
                final now = DateTime.now();
                final todayStart = DateTime(now.year, now.month, now.day);
                final currentName = user?.name.toLowerCase().trim() ?? '';
                final currentDept =
                    (user?.department ?? '').toLowerCase().trim();
                final scopedTasks = activeView == 'my_tasks' &&
                        currentName.isNotEmpty
                    ? rawTasks
                        .where(
                          (t) =>
                              (t.assigneeName ?? '').toLowerCase().trim() ==
                              currentName,
                        )
                        .toList()
                    : activeView == 'created_by_me' && currentName.isNotEmpty
                        ? rawTasks
                            .where(
                              (t) =>
                                  (t.creatorName ?? '').toLowerCase().trim() ==
                                  currentName,
                            )
                            .toList()
                        : activeView == 'team_tasks' &&
                                currentDept.isNotEmpty &&
                                user?.isAdmin != true
                            ? rawTasks
                                .where(
                                  (t) =>
                                      (t.department ?? '').trim().isEmpty ||
                                      t.department!
                                              .toLowerCase()
                                              .trim() ==
                                          currentDept,
                                )
                                .toList()
                            : rawTasks;
                final tasks = activeView == 'completed_today'
                    ? scopedTasks.where((t) {
                        if (t.status.toLowerCase() != 'completed') return false;
                        final dt = t.updatedAt != null
                            ? DateTime.tryParse(t.updatedAt!)?.toLocal()
                            : null;
                        if (dt == null) return false;
                        return dt.year == now.year &&
                            dt.month == now.month &&
                            dt.day == now.day;
                      }).toList()
                    : activeView == 'overdue'
                        ? scopedTasks.where((t) {
                            final st = t.status.toLowerCase();
                            if (st == 'completed' || st == 'cancelled') {
                              return false;
                            }
                            final due = t.dueDate != null
                                ? DateTime.tryParse(t.dueDate!)?.toLocal()
                                : null;
                            return due != null && due.isBefore(todayStart);
                          }).toList()
                        : scopedTasks;
                final filteredTasks = (_searchQuery.isEmpty
                    ? List<TaskModel>.from(tasks)
                    : tasks.where((t) {
                        final q = _searchQuery.toLowerCase();
                        return t.title.toLowerCase().contains(q) ||
                            (t.projectName ?? '').toLowerCase().contains(q) ||
                            'tsk-${t.id}'.contains(q) ||
                            t.id.toString().contains(q);
                      }).toList())
                  ..sort((a, b) {
                    final aDt = a.updatedAt != null
                        ? DateTime.tryParse(a.updatedAt!)
                        : null;
                    final bDt = b.updatedAt != null
                        ? DateTime.tryParse(b.updatedAt!)
                        : null;
                    if (aDt != null && bDt != null) {
                      final cmp = bDt.compareTo(aDt);
                      if (cmp != 0) return cmp;
                    }
                    return b.id.compareTo(a.id);
                  });
                if (filteredTasks.isEmpty) {
                  return const EmptyStateView(
                    title: 'No tasks found',
                    subtitle: 'Tasks assigned to you will appear here.',
                    icon: Icons.task_alt_outlined,
                  );
                }
                final deptLabel = (user?.department?.isNotEmpty == true)
                    ? user!.department!
                    : 'All Departments';
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  itemCount: filteredTasks.length + 1,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, idx) {
                    if (idx == 0) {
                      return Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primary,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              '$deptLabel  ${filteredTasks.length}',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Showing tasks from your department only',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(color: AppColors.textMuted),
                            ),
                          ),
                        ],
                      );
                    }
                    final t = filteredTasks[idx - 1];
                    final isDone = t.status.toLowerCase() == 'completed';
                    final progress = isDone
                        ? 1.0
                        : t.status.toLowerCase() == 'in_review'
                            ? 0.75
                            : t.status.toLowerCase() == 'in_progress'
                                ? 0.5
                                : 0.0;
                    final assignee = t.assigneeName ?? user?.name ?? 'Team';
                    final initials = assignee
                        .trim()
                        .split(' ')
                        .where((w) => w.isNotEmpty)
                        .take(2)
                        .map((w) => w[0].toUpperCase())
                        .join();

                    return Card(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => _showTaskQuickSheet(context, t, user),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text.rich(
                                      TextSpan(
                                        children: [
                                          TextSpan(
                                            text:
                                                'TSK-${t.id.toString().padLeft(5, '0')}  •  ',
                                            style: const TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                              color: AppColors.textMuted,
                                            ),
                                          ),
                                          TextSpan(
                                            text: t.projectName ?? 'General',
                                            style: const TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                              color: AppColors.primary,
                                            ),
                                          ),
                                        ],
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  StatusBadge(status: t.priority),
                                  const SizedBox(width: 6),
                                  StatusBadge(status: t.status),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(
                                    isDone
                                        ? Icons.check_box
                                        : Icons.check_box_outline_blank,
                                    size: 18,
                                    color: isDone
                                        ? AppColors.primary
                                        : AppColors.textMuted,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      t.title,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleSmall
                                          ?.copyWith(
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(999),
                                      child: LinearProgressIndicator(
                                        value: progress,
                                        minHeight: 6,
                                        backgroundColor: AppColors.surfaceMuted,
                                        color: isDone
                                            ? AppColors.primary
                                            : AppColors.info,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Text(
                                    '${(progress * 100).round()}%',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textSecondary,
                                      fontFeatures: [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Row(
                                    children: [
                                      CircleAvatar(
                                        radius: 12,
                                        backgroundColor: AppColors.primaryDark,
                                        backgroundImage:
                                            (t.assigneeAvatar != null &&
                                                    t.assigneeAvatar!
                                                        .isNotEmpty)
                                                ? CachedNetworkImageProvider(
                                                    Env.resolveUrl(
                                                      t.assigneeAvatar,
                                                    ),
                                                  )
                                                : null,
                                        child: (t.assigneeAvatar != null &&
                                                t.assigneeAvatar!.isNotEmpty)
                                            ? null
                                            : Text(
                                                initials.isEmpty
                                                    ? 'U'
                                                    : initials,
                                                style: const TextStyle(
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w700,
                                                  color: Colors.white,
                                                ),
                                              ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        assignee,
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall
                                            ?.copyWith(
                                              color: AppColors.textSecondary,
                                              fontWeight: FontWeight.w500,
                                            ),
                                      ),
                                    ],
                                  ),
                                  if (t.dueDate != null)
                                    Row(
                                      children: [
                                        const Icon(
                                          Icons.calendar_today_outlined,
                                          size: 13,
                                          color: AppColors.textMuted,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          formatDisplayDate(t.dueDate),
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall
                                              ?.copyWith(
                                                color: AppColors.textMuted,
                                              ),
                                        ),
                                      ],
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
  void _showTaskQuickSheet(
    BuildContext context,
    TaskModel t,
    dynamic user,
  ) {
    final isDone = t.status.toLowerCase() == 'completed';
    final progress = isDone
        ? 1.0
        : t.status.toLowerCase() == 'in_review'
            ? 0.75
            : t.status.toLowerCase() == 'in_progress'
                ? 0.5
                : 0.0;
    final assignee = t.assigneeName ?? user?.name ?? 'Team';
    final initials = assignee
        .toString()
        .trim()
        .split(' ')
        .where((w) => w.isNotEmpty)
        .take(2)
        .map((w) => w[0].toUpperCase())
        .join();
    final String dept = (t.department?.isNotEmpty == true)
        ? t.department!
        : '—';
    final bool isSelfTask = (t.assigneeName ?? '').toLowerCase().trim() ==
        (user?.name ?? '').toString().toLowerCase().trim();
    String designation = (t.assigneeDesignation ?? '').trim();
    if (designation.isEmpty && (t.assigneeName ?? '').trim().isNotEmpty) {
      final delegates =
          ref.read(staffTaskDelegatesProvider).asData?.value ?? const [];
      for (final m in delegates) {
        if (m.name.toLowerCase().trim() ==
            t.assigneeName!.toLowerCase().trim()) {
          designation = (m.designation ?? '').trim();
          break;
        }
      }
    }
    if (designation.isEmpty && isSelfTask) {
      designation = (user?.designation ?? '').toString().trim();
    }

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Text(
                    'TSK-${t.id.toString().padLeft(5, '0')}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textMuted,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      t.projectName ?? 'General',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(Icons.close, size: 18),
                    style: IconButton.styleFrom(
                      backgroundColor: AppColors.surfaceMuted,
                      minimumSize: const Size(32, 32),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                t.title,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  StatusBadge(status: t.priority),
                  StatusBadge(status: t.status),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Assignee',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.textMuted,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              CircleAvatar(
                                radius: 11,
                                backgroundColor: AppColors.primaryDark,
                                backgroundImage: (t.assigneeAvatar != null &&
                                        t.assigneeAvatar!.isNotEmpty)
                                    ? CachedNetworkImageProvider(
                                        Env.resolveUrl(t.assigneeAvatar),
                                      )
                                    : null,
                                child: (t.assigneeAvatar != null &&
                                        t.assigneeAvatar!.isNotEmpty)
                                    ? null
                                    : Text(
                                        initials.isEmpty ? 'U' : initials,
                                        style: const TextStyle(
                                          fontSize: 9,
                                          fontWeight: FontWeight.w700,
                                          color: Colors.white,
                                        ),
                                      ),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  assignee.toString(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Due Date',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.textMuted,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              const Icon(
                                Icons.calendar_today_outlined,
                                size: 14,
                                color: AppColors.textMuted,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  t.dueDate != null
                                      ? formatDisplayDate(t.dueDate)
                                      : 'Not set',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Department',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          dept
                              .split(' ')
                              .where((w) => w.isNotEmpty)
                              .map((w) => w[0].toUpperCase() + w.substring(1))
                              .join(' '),
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (designation.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceMuted,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              designation
                                  .split(' ')
                                  .where((w) => w.isNotEmpty)
                                  .map(
                                    (w) => w[0].toUpperCase() + w.substring(1),
                                  )
                                  .join(' '),
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Completion Progress',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          '${(progress * 100).round()}%',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 6,
                        backgroundColor: AppColors.surfaceMuted,
                        color: isDone ? AppColors.primary : AppColors.info,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        context.push('/staff/tasks/${t.id}');
                      },
                      icon: const Icon(Icons.open_in_new, size: 16),
                      label: const Text('Full Details'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.success,
                      ),
                      onPressed: () => Navigator.pop(ctx),
                      icon: const Icon(Icons.check, size: 18),
                      label: const Text('Done'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class StaffTaskDetailScreen extends ConsumerStatefulWidget {
  const StaffTaskDetailScreen({super.key, required this.taskId});

  final int taskId;

  @override
  ConsumerState<StaffTaskDetailScreen> createState() =>
      _StaffTaskDetailScreenState();
}

class _StaffTaskDetailScreenState
    extends ConsumerState<StaffTaskDetailScreen> {
  final _commentCtrl = TextEditingController();
  final _subtaskCtrl = TextEditingController();
  bool _sendingComment = false;

  @override
  void dispose() {
    _commentCtrl.dispose();
    _subtaskCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickStatusSheet(
    BuildContext context,
    List<String> statuses,
    String currentStatus,
  ) async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: statuses
              .map(
                (s) => ListTile(
                  title: Text(s.replaceAll('_', ' ').toUpperCase()),
                  trailing: s == currentStatus
                      ? const Icon(Icons.check, color: AppColors.primary)
                      : null,
                  onTap: () => Navigator.of(ctx).pop(s),
                ),
              )
              .toList(),
        ),
      ),
    );
    if (picked != null && picked != currentStatus) {
      _updateStatus(picked);
    }
  }

  Future<void> _updateStatus(String newStatus) async {
    HapticFeedback.lightImpact();
    try {
      await ref
          .read(staffRepositoryProvider)
          .updateTaskStatus(widget.taskId, newStatus);
      ref.invalidate(staffTaskDetailProvider(widget.taskId));
      ref.invalidate(staffTasksProvider);
      ref.invalidate(staffTasksStatsProvider);
      if (mounted) showAppSnackBar(context, 'Task status updated.');
    } catch (e) {
      if (mounted) showAppSnackBar(context, e.toString(), isError: true);
    }
  }

  Future<void> _sendComment() async {
    final text = _commentCtrl.text.trim();
    if (text.isEmpty) return;
    setState(() => _sendingComment = true);
    try {
      await ref
          .read(staffRepositoryProvider)
          .addTaskComment(widget.taskId, text);
      _commentCtrl.clear();
      ref.invalidate(staffTaskDetailProvider(widget.taskId));
    } catch (e) {
      if (mounted) showAppSnackBar(context, e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _sendingComment = false);
    }
  }

  Future<void> _editComment(TaskCommentModel comment) async {
    final ctrl = TextEditingController(text: comment.body);
    final updated = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Comment'),
        content: TextField(
          controller: ctrl,
          maxLines: 3,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Update your comment...',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    Future.delayed(const Duration(milliseconds: 300), ctrl.dispose);
    if (updated == null || updated.isEmpty || updated == comment.body) return;
    try {
      await ref
          .read(staffRepositoryProvider)
          .updateTaskComment(widget.taskId, comment.id, updated);
      ref.invalidate(staffTaskDetailProvider(widget.taskId));
      if (mounted) showAppSnackBar(context, 'Comment updated.');
    } catch (e) {
      if (mounted) showAppSnackBar(context, e.toString(), isError: true);
    }
  }

  Future<void> _deleteComment(TaskCommentModel comment) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Comment'),
        content: const Text('Are you sure you want to delete this comment?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    try {
      await ref
          .read(staffRepositoryProvider)
          .deleteTaskComment(widget.taskId, comment.id);
      ref.invalidate(staffTaskDetailProvider(widget.taskId));
      if (mounted) showAppSnackBar(context, 'Comment deleted.');
    } catch (e) {
      if (mounted) showAppSnackBar(context, e.toString(), isError: true);
    }
  }

  Future<void> _showDelegateSheet(BuildContext context, TaskModel task) async {
    final searchCtrl = TextEditingController();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Consumer(
        builder: (ctx, modalRef, _) => StatefulBuilder(
          builder: (ctx, setPickState) {
            final currentUser = modalRef.read(authProvider).user;
            final canDelegateUp =
                currentUser != null && (currentUser.isManager || currentUser.isAdmin);
            final members = modalRef
                .watch(_staffTaskDelegatesProvider)
                .maybeWhen(
                  data: (m) => canDelegateUp
                      ? m
                      : m
                          .where(
                            (tm) =>
                                !(tm.designation ?? '')
                                    .toLowerCase()
                                    .contains('manager') &&
                                !(tm.designation ?? '')
                                    .toLowerCase()
                                    .contains('admin'),
                          )
                          .toList(),
                  orElse: () => const [],
                );
            final q = searchCtrl.text.trim().toLowerCase();
            final filtered = q.isEmpty
                ? members
                : members
                    .where(
                      (m) =>
                          m.name.toLowerCase().contains(q) ||
                          (m.department ?? '').toLowerCase().contains(q),
                    )
                    .toList();
            return SizedBox(
              height: MediaQuery.of(ctx).size.height * 0.55,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                    child: TextField(
                      controller: searchCtrl,
                      onChanged: (_) => setPickState(() {}),
                      decoration: const InputDecoration(
                        hintText: 'Delegate task to...',
                        prefixIcon: Icon(Icons.search, size: 18),
                        isDense: true,
                      ),
                    ),
                  ),
                  Expanded(
                    child: ListView(
                      children: filtered.map((m) {
                        final String initials = m.name
                            .toString()
                            .trim()
                            .split(' ')
                            .where((String w) => w.isNotEmpty)
                            .take(2)
                            .map((String w) => w[0].toUpperCase())
                            .join();
                        return ListTile(
                          leading: CircleAvatar(
                            radius: 16,
                            backgroundImage: (m.avatar != null &&
                                    m.avatar.toString().isNotEmpty)
                                ? CachedNetworkImageProvider(
                                    Env.resolveUrl(m.avatar.toString()),
                                  )
                                : null,
                            child: (m.avatar != null &&
                                    m.avatar.toString().isNotEmpty)
                                ? null
                                : Text(
                                    initials.isEmpty ? 'U' : initials,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                          ),
                          title: Text(m.name),
                          subtitle: (m.department ?? '').isNotEmpty
                              ? Text(m.department!)
                              : null,
                          onTap: () async {
                            Navigator.pop(ctx);
                            try {
                              await ref
                                  .read(staffRepositoryProvider)
                                  .delegateTask(task.id, m.id);
                              ref.invalidate(staffTaskDetailProvider(task.id));
                              if (mounted) {
                                showAppSnackBar(
                                  this.context,
                                  'Delegated to ${m.name}.',
                                );
                              }
                            } catch (e) {
                              if (mounted) {
                                showAppSnackBar(
                                  this.context,
                                  e.toString(),
                                  isError: true,
                                );
                              }
                            }
                          },
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _showEditTaskSheet(BuildContext context, TaskModel task) async {
    final titleCtrl = TextEditingController(text: task.title);
    final descCtrl = TextEditingController(text: task.description ?? '');
    String priority = ['low', 'medium', 'high', 'urgent'].contains(task.priority)
        ? task.priority
        : 'medium';
    String status = task.status;
    DateTime? dueDate =
        task.dueDate != null ? DateTime.tryParse(task.dueDate!)?.toLocal() : null;
    bool saving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            16,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Edit Task',
                  style: Theme.of(ctx)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(labelText: 'Title'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: descCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'Description'),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: AppPickerField<String>(
                        value: priority,
                        labelText: 'Priority',
                        options: const [
                          AppPickerOption(value: 'low', label: 'LOW'),
                          AppPickerOption(value: 'medium', label: 'MEDIUM'),
                          AppPickerOption(value: 'high', label: 'HIGH'),
                          AppPickerOption(value: 'urgent', label: 'URGENT'),
                        ],
                        onSelected: (v) => setSheetState(() => priority = v),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: AppPickerField<String>(
                        value: status,
                        labelText: 'Status',
                        options: const [
                          AppPickerOption(value: 'open', label: 'OPEN'),
                          AppPickerOption(
                            value: 'in_progress',
                            label: 'IN PROGRESS',
                          ),
                          AppPickerOption(value: 'rework', label: 'REWORK'),
                          AppPickerOption(value: 'blocked', label: 'BLOCKED'),
                          AppPickerOption(value: 'on_hold', label: 'ON HOLD'),
                          AppPickerOption(
                            value: 'in_review',
                            label: 'IN REVIEW',
                          ),
                          AppPickerOption(
                            value: 'completed',
                            label: 'COMPLETED',
                          ),
                          AppPickerOption(
                            value: 'cancelled',
                            label: 'CANCELLED',
                          ),
                        ],
                        onSelected: (v) => setSheetState(() => status = v),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                InkWell(
                  onTap: () async {
                    final now = DateTime.now();
                    final picked = await showDatePicker(
                      context: ctx,
                      initialDate: dueDate ?? now,
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2035),
                    );
                    if (picked != null) {
                      setSheetState(() => dueDate = picked);
                    }
                  },
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Due Date',
                      suffixIcon: Icon(Icons.calendar_today_outlined, size: 18),
                    ),
                    child: Text(
                      dueDate != null
                          ? '${dueDate!.year}-${dueDate!.month.toString().padLeft(2, '0')}-${dueDate!.day.toString().padLeft(2, '0')}'
                          : 'Not set',
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: saving
                      ? null
                      : () async {
                          final newTitle = titleCtrl.text.trim();
                          if (newTitle.isEmpty) return;
                          setSheetState(() => saving = true);
                          try {
                            await ref.read(staffRepositoryProvider).updateTask(
                              task.id,
                              {
                                'title': newTitle,
                                'description': descCtrl.text.trim(),
                                'priority': priority,
                                'status': status,
                                if (dueDate != null)
                                  'due_date':
                                      '${dueDate!.year}-${dueDate!.month.toString().padLeft(2, '0')}-${dueDate!.day.toString().padLeft(2, '0')}',
                              },
                            );
                            ref.invalidate(staffTaskDetailProvider(task.id));
                            if (ctx.mounted) Navigator.pop(ctx);
                            if (mounted) {
                              showAppSnackBar(this.context, 'Task updated.');
                            }
                          } catch (e) {
                            setSheetState(() => saving = false);
                            if (mounted) {
                              showAppSnackBar(
                                this.context,
                                e.toString(),
                                isError: true,
                              );
                            }
                          }
                        },
                  child: Text(saving ? 'Saving...' : 'Save Changes'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final asyncTask = ref.watch(staffTaskDetailProvider(widget.taskId));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Task Detail'),
        actions: [
          asyncTask.maybeWhen(
            data: (task) {
              final currentUser = ref.watch(authProvider).user;
              final currentName = currentUser?.name.toLowerCase().trim();
              final isCreator = (currentUser != null &&
                      task.creatorId != null &&
                      task.creatorId == currentUser.id) ||
                  (currentName != null &&
                      currentName.isNotEmpty &&
                      task.creatorName?.toLowerCase().trim() == currentName);
              final creatorRole = (task.creatorRole ?? '').toLowerCase();
              final createdByManagerOrAdmin = creatorRole.contains('manager') ||
                  creatorRole.contains('admin');
              final desig = (currentUser?.designation ?? '').toLowerCase();
              final isManagerOrAdmin = currentUser != null &&
                  (currentUser.isManager ||
                      currentUser.isAdmin ||
                      currentUser.role.toLowerCase() == 'manager' ||
                      desig.contains('manager') ||
                      desig.contains('lead') ||
                      desig.contains('head'));
              final canDelete = task.canDelete ??
                  (isCreator || (isManagerOrAdmin && !createdByManagerOrAdmin));
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'Delegate Task',
                    icon: const Icon(Icons.person_add_alt_1_outlined),
                    onPressed: () => _showDelegateSheet(context, task),
                  ),
                  if (isCreator)
                    IconButton(
                      tooltip: 'Edit Task',
                      icon: const Icon(Icons.edit_outlined),
                      onPressed: () => _showEditTaskSheet(context, task),
                    ),
                  if (canDelete)
                    IconButton(
                      tooltip: 'Delete Task',
                      icon: const Icon(
                        Icons.delete_outline,
                        color: AppColors.danger,
                      ),
                      onPressed: () async {
                        final ok = await showConfirmDialog(
                          context,
                          title: 'Delete Task',
                          message: 'Delete "${task.title}"?',
                          confirmLabel: 'Delete',
                          destructive: true,
                        );
                        if (!ok || !context.mounted) return;
                        try {
                          await ref
                              .read(staffRepositoryProvider)
                              .deleteTask(task.id);
                          ref.invalidate(staffTasksProvider);
                          ref.invalidate(staffTasksStatsProvider);
                          if (context.mounted) {
                            showAppSnackBar(context, 'Task deleted.');
                            context.pop();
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
              );
            },
            orElse: () => const SizedBox.shrink(),
          ),
        ],
      ),
      body: asyncTask.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorStateView(
          error: e,
          onRetry: () => ref.invalidate(staffTaskDetailProvider(widget.taskId)),
        ),
        data: (task) {
          const statuses = [
            'open',
            'in_progress',
            'rework',
            'blocked',
            'on_hold',
            'in_review',
            'completed',
            'cancelled',
          ];
          final currentStatus = statuses.contains(task.status)
              ? task.status
              : 'open';

          return Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        gradient: AppColors.heroGradient,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.primary.withValues(alpha: 0.22),
                            blurRadius: 16,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                'TSK-${task.id.toString().padLeft(5, '0')}',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white.withValues(alpha: 0.78),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  task.projectName ?? 'General',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            task.title,
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              StatusBadge(
                                status: task.priority,
                                color: Colors.white,
                              ),
                              StatusBadge(
                                status: task.status,
                                color: Colors.white,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            InfoRow(
                              label: 'Project',
                              value: task.projectName ?? 'General',
                            ),
                            InfoRow(label: 'Priority', value: task.priority),
                            InfoRow(
                              label: 'Due Date',
                              value: formatDisplayDate(task.dueDate),
                            ),
                            const SizedBox(height: 12),
                            InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: () => _pickStatusSheet(
                                context,
                                statuses,
                                currentStatus,
                              ),
                              child: InputDecorator(
                                decoration: const InputDecoration(
                                  labelText: 'Status',
                                  suffixIcon: Icon(Icons.arrow_drop_down),
                                ),
                                child: Text(
                                  currentStatus
                                      .replaceAll('_', ' ')
                                      .toUpperCase(),
                                ),
                              ),
                            ),
                            if (task.description != null) ...[
                              const Divider(height: 24),
                              Text(task.description!),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    const SectionHeader(title: 'Subtasks'),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _subtaskCtrl,
                            decoration: const InputDecoration(
                              hintText: 'Add a subtask...',
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton.filled(
                          onPressed: () async {
                            final title = _subtaskCtrl.text.trim();
                            if (title.isEmpty) return;
                            try {
                              await ref
                                  .read(staffRepositoryProvider)
                                  .createTaskSubtask(widget.taskId, title);
                              _subtaskCtrl.clear();
                              ref.invalidate(
                                staffTaskDetailProvider(widget.taskId),
                              );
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
                          icon: const Icon(Icons.add),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (task.subtasks.isEmpty)
                      const Text(
                        'No subtasks yet.',
                        style: TextStyle(color: AppColors.textMuted),
                      )
                    else
                      ...task.subtasks.map(
                        (s) => Card(
                          margin: const EdgeInsets.only(bottom: 6),
                          child: CheckboxListTile(
                            value: s.isCompleted,
                            title: Text(
                              s.title,
                              style: TextStyle(
                                decoration: s.isCompleted
                                    ? TextDecoration.lineThrough
                                    : null,
                              ),
                            ),
                            onChanged: (v) async {
                              if (v == null) return;
                              HapticFeedback.lightImpact();
                              await ref
                                  .read(staffRepositoryProvider)
                                  .toggleTaskSubtask(widget.taskId, s.id, v);
                              ref.invalidate(
                                staffTaskDetailProvider(widget.taskId),
                              );
                            },
                            secondary: IconButton(
                              icon: const Icon(
                                Icons.delete_outline,
                                size: 18,
                                color: AppColors.danger,
                              ),
                              onPressed: () async {
                                await ref
                                    .read(staffRepositoryProvider)
                                    .deleteTaskSubtask(widget.taskId, s.id);
                                ref.invalidate(
                                  staffTaskDetailProvider(widget.taskId),
                                );
                              },
                            ),
                          ),
                        ),
                      ),
                    const SizedBox(height: 16),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'ACCOUNTABLE OWNER',
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(
                                    color: AppColors.textMuted,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.6,
                                  ),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                CircleAvatar(
                                  radius: 18,
                                  backgroundColor: AppColors.primary
                                      .withValues(alpha: 0.12),
                                  backgroundImage: (task.assigneeAvatar !=
                                              null &&
                                          task.assigneeAvatar!.isNotEmpty)
                                      ? CachedNetworkImageProvider(
                                          Env.resolveUrl(task.assigneeAvatar),
                                        )
                                      : null,
                                  child: (task.assigneeAvatar != null &&
                                          task.assigneeAvatar!.isNotEmpty)
                                      ? null
                                      : Text(
                                          (task.assigneeName?.isNotEmpty ??
                                                  false)
                                              ? task.assigneeName![0]
                                                  .toUpperCase()
                                              : 'U',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.primary,
                                          ),
                                        ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    task.assigneeName ?? 'Unassigned',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 15,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            InfoRow(
                              label: 'Creator',
                              value: task.creatorName ?? '—',
                            ),
                            InfoRow(
                              label: 'Department',
                              value: (task.department != null &&
                                      task.department!.isNotEmpty)
                                  ? task.department!
                                      .split(' ')
                                      .where((w) => w.isNotEmpty)
                                      .map(
                                        (w) =>
                                            w[0].toUpperCase() + w.substring(1),
                                      )
                                      .join(' ')
                                  : '—',
                            ),
                            InfoRow(
                              label: 'Review',
                              value: task.reviewStatus ?? 'Not required',
                            ),
                            InfoRow(
                              label: 'Updated',
                              value: formatDisplayDateTime(task.updatedAt),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    const SectionHeader(title: 'Comments'),
                    const SizedBox(height: 8),
                    if (task.comments.isEmpty)
                      const Text(
                        'No comments yet.',
                        style: TextStyle(color: AppColors.textMuted),
                      )
                    else
                      ...task.comments.map(
                        (c) => Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Card(
                            child: ListTile(
                              title: Text(
                                c.authorName ?? 'Member',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                              subtitle: Text(
                                '${c.body}\n${formatDisplayDateTime(c.createdAt)}',
                              ),
                              isThreeLine: true,
                              trailing: PopupMenuButton<String>(
                                onSelected: (value) {
                                  if (value == 'edit') {
                                    _editComment(c);
                                  } else if (value == 'delete') {
                                    _deleteComment(c);
                                  }
                                },
                                itemBuilder: (_) => const [
                                  PopupMenuItem(
                                    value: 'edit',
                                    child: Text('Edit'),
                                  ),
                                  PopupMenuItem(
                                    value: 'delete',
                                    child: Text('Delete'),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _commentCtrl,
                          decoration: const InputDecoration(
                            hintText: 'Write a comment...',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        onPressed: _sendingComment ? null : _sendComment,
                        icon: _sendingComment
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.send),
                      ),
                    ],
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

