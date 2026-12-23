import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/env.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../auth/presentation/auth_provider.dart';
import '../data/staff_repository.dart';
import '../domain/staff_models.dart';

final staffTasksProvider = FutureProvider.family<List<TaskModel>,
    ({String? status, String? view})>((ref, params) {
  return ref
      .watch(staffRepositoryProvider)
      .getTasks(status: params.status, view: params.view);
});

final staffTasksStatsProvider = FutureProvider<Map<String, dynamic>>((ref) {
  return ref.watch(staffRepositoryProvider).getTasksStats();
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

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;
    final canViewTeamTasks = user != null && (user.isManager || user.isAdmin);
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
                height: 76,
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  scrollDirection: Axis.horizontal,
                  itemCount: entries.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 10),
                  itemBuilder: (context, idx) {
                    final e = entries[idx];
                    final label = e.key
                        .replaceAll('_', ' ')
                        .split(' ')
                        .where((w) => w.isNotEmpty)
                        .map((w) => w[0].toUpperCase() + w.substring(1))
                        .join(' ');
                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            e.value.toString(),
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          Text(
                            label,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textMuted,
                            ),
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
            height: 46,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              scrollDirection: Axis.horizontal,
              itemCount: visibleViews.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, idx) {
                final (key, label) = visibleViews[idx];
                final selected = activeView == key;
                return ChoiceChip(
                  label: Text(label),
                  selected: selected,
                  onSelected: (_) => setState(() {
                    _selectedView = key;
                    if (key == 'overdue' || key == 'completed_today') {
                      _selectedStatus = null;
                    }
                  }),
                );
              },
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
                final tasks = activeView == 'completed_today'
                    ? rawTasks.where((t) {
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
                        ? rawTasks.where((t) {
                            final st = t.status.toLowerCase();
                            if (st == 'completed' || st == 'cancelled') {
                              return false;
                            }
                            final due = t.dueDate != null
                                ? DateTime.tryParse(t.dueDate!)?.toLocal()
                                : null;
                            return due != null && due.isBefore(todayStart);
                          }).toList()
                        : rawTasks;
                if (tasks.isEmpty) {
                  return const EmptyStateView(
                    title: 'No tasks found',
                    subtitle: 'Tasks assigned to you will appear here.',
                    icon: Icons.task_alt_outlined,
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: tasks.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, idx) {
                    final t = tasks[idx];
                    return Card(
                      child: ListTile(
                        onTap: () => context.push('/staff/tasks/${t.id}'),
                        title: Text(
                          t.title,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          '${t.projectName ?? 'General'} • Priority: ${t.priority}'
                          '${t.dueDate != null ? ' • Due ${formatDisplayDate(t.dueDate)}' : ''}',
                        ),
                        trailing: StatusBadge(status: t.status),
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

  @override
  Widget build(BuildContext context) {
    final asyncTask = ref.watch(staffTaskDetailProvider(widget.taskId));

    return Scaffold(
      appBar: AppBar(title: const Text('Task Detail')),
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
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              task.title,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: 10),
                            InfoRow(
                              label: 'Project',
                              value: task.projectName ?? '—',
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
                              value: task.department ?? '—',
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

