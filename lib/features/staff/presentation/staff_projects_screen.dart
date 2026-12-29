import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/env.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../admin/data/admin_repository.dart';
import '../../auth/presentation/auth_provider.dart';
import '../data/staff_repository.dart';
import '../domain/staff_models.dart';
import 'staff_shell.dart';
import 'staff_tasks_screen.dart';

final staffProjectsProvider = FutureProvider<List<ProjectModel>>((ref) {
  return ref.watch(staffRepositoryProvider).getProjects();
});

final staffProjectDetailProvider =
    FutureProvider.family<ProjectModel, int>((ref, id) {
  return ref.watch(staffRepositoryProvider).getProject(id);
});

final staffProjectUpdatesProvider =
    FutureProvider.family<List<ProjectUpdateModel>, int>((ref, id) {
  return ref.watch(staffRepositoryProvider).getProjectUpdates(id);
});

class StaffProjectsListView extends ConsumerStatefulWidget {
  const StaffProjectsListView({super.key});

  @override
  ConsumerState<StaffProjectsListView> createState() =>
      _StaffProjectsListViewState();
}

class _StaffProjectsListViewState extends ConsumerState<StaffProjectsListView> {
  final _searchCtrl = TextEditingController();
  String _searchQuery = '';
  String _selectedFilter = 'all';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _showAddTaskSheet(
    BuildContext context,
    ProjectModel project,
  ) async {
    final titleCtrl = TextEditingController();
    String priority = 'medium';
    DateTime? dueDate;
    bool saving = false;

    String fmtDate(DateTime d) =>
        '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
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
                  'Add Task to ${project.name}',
                  style: Theme.of(ctx)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(labelText: 'Task title *'),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: priority,
                        decoration:
                            const InputDecoration(labelText: 'Priority'),
                        items: const ['low', 'medium', 'high', 'urgent']
                            .map(
                              (p) => DropdownMenuItem(
                                value: p,
                                child: Text(p.toUpperCase()),
                              ),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setSheetState(() => priority = v);
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: InkWell(
                        onTap: () async {
                          final picked = await showDatePicker(
                            context: ctx,
                            initialDate: dueDate ?? DateTime.now(),
                            firstDate: DateTime(2020),
                            lastDate: DateTime(2035),
                          );
                          if (picked != null) {
                            setSheetState(() => dueDate = picked);
                          }
                        },
                        child: InputDecorator(
                          decoration: const InputDecoration(
                            labelText: 'Due date',
                            suffixIcon:
                                Icon(Icons.calendar_today_outlined, size: 16),
                          ),
                          child: Text(
                            dueDate != null ? fmtDate(dueDate!) : 'Not set',
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: saving
                      ? null
                      : () async {
                          final title = titleCtrl.text.trim();
                          if (title.isEmpty) return;
                          setSheetState(() => saving = true);
                          try {
                            await ref
                                .read(adminRepositoryProvider)
                                .createTask(
                                  title: title,
                                  projectId: project.id,
                                  priority: priority,
                                  dueDate: dueDate != null
                                      ? fmtDate(dueDate!)
                                      : null,
                                );
                            ref.invalidate(
                              staffTasksProvider(
                                (status: null, view: 'my_tasks'),
                              ),
                            );
                            ref.invalidate(
                              staffProjectDetailProvider(project.id),
                            );
                            if (ctx.mounted) Navigator.pop(ctx);
                            if (mounted) {
                              showAppSnackBar(this.context, 'Task added.');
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
                  child: Text(saving ? 'Adding...' : 'Add Task'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showEditProjectSheet(
    BuildContext context,
    ProjectModel project,
  ) async {
    final nameCtrl = TextEditingController(text: project.name);
    final clientCtrl = TextEditingController(text: project.customerName ?? '');
    final descCtrl = TextEditingController(text: project.description ?? '');
    const statuses = [
      'active',
      'in_progress',
      'on_hold',
      'in_review',
      'completed',
      'cancelled',
    ];
    String status = statuses.contains(project.status.toLowerCase())
        ? project.status.toLowerCase()
        : 'active';
    DateTime? startDate = project.startDate != null
        ? DateTime.tryParse(project.startDate!)?.toLocal()
        : null;
    DateTime? dueDate = project.deadline != null
        ? DateTime.tryParse(project.deadline!)?.toLocal()
        : null;
    bool saving = false;

    String fmtDate(DateTime d) =>
        '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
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
                  'Edit Project',
                  style: Theme.of(ctx)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Project title'),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: clientCtrl,
                        decoration:
                            const InputDecoration(labelText: 'Client / POC'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: status,
                        decoration: const InputDecoration(labelText: 'Status'),
                        items: statuses
                            .map(
                              (s) => DropdownMenuItem(
                                value: s,
                                child: Text(
                                  s.replaceAll('_', ' ').toUpperCase(),
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setSheetState(() => status = v);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: () async {
                          final picked = await showDatePicker(
                            context: ctx,
                            initialDate: startDate ?? DateTime.now(),
                            firstDate: DateTime(2020),
                            lastDate: DateTime(2035),
                          );
                          if (picked != null) {
                            setSheetState(() => startDate = picked);
                          }
                        },
                        child: InputDecorator(
                          decoration: const InputDecoration(
                            labelText: 'Start date',
                            suffixIcon:
                                Icon(Icons.calendar_today_outlined, size: 16),
                          ),
                          child: Text(
                            startDate != null ? fmtDate(startDate!) : 'Not set',
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: InkWell(
                        onTap: () async {
                          final picked = await showDatePicker(
                            context: ctx,
                            initialDate: dueDate ?? DateTime.now(),
                            firstDate: DateTime(2020),
                            lastDate: DateTime(2035),
                          );
                          if (picked != null) {
                            setSheetState(() => dueDate = picked);
                          }
                        },
                        child: InputDecorator(
                          decoration: const InputDecoration(
                            labelText: 'Due date',
                            suffixIcon:
                                Icon(Icons.calendar_today_outlined, size: 16),
                          ),
                          child: Text(
                            dueDate != null ? fmtDate(dueDate!) : 'Not set',
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: descCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'Description'),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: saving
                      ? null
                      : () async {
                          final title = nameCtrl.text.trim();
                          if (title.isEmpty) return;
                          setSheetState(() => saving = true);
                          try {
                            await ref
                                .read(adminRepositoryProvider)
                                .updateProject(project.id, {
                              'title': title,
                              'name': title,
                              'status': status,
                              if (clientCtrl.text.trim().isNotEmpty)
                                'client_name': clientCtrl.text.trim(),
                              'description': descCtrl.text.trim(),
                              if (startDate != null)
                                'start_date': fmtDate(startDate!),
                              if (dueDate != null) ...{
                                'due_date': fmtDate(dueDate!),
                                'deadline': fmtDate(dueDate!),
                              },
                            });
                            ref.invalidate(
                              staffProjectDetailProvider(project.id),
                            );
                            ref.invalidate(staffProjectsProvider);
                            if (ctx.mounted) Navigator.pop(ctx);
                            if (mounted) {
                              showAppSnackBar(this.context, 'Project updated.');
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
    final asyncProjects = ref.watch(staffProjectsProvider);
    final teamTasks = ref
        .watch(staffTasksProvider((status: null, view: 'team_tasks')))
        .maybeWhen(data: (t) => t, orElse: () => const <TaskModel>[]);
    final myTasks = ref
        .watch(staffTasksProvider((status: null, view: 'my_tasks')))
        .maybeWhen(data: (t) => t, orElse: () => const <TaskModel>[]);
    final allTasks = teamTasks.isNotEmpty ? teamTasks : myTasks;

    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(staffProjectsProvider),
      child: asyncProjects.when(
        loading: () => const SkeletonListView(),
        error: (e, _) => ErrorStateView(
          error: e,
          onRetry: () => ref.invalidate(staffProjectsProvider),
        ),
        data: (rawProjects) {
          final currentDept = (user?.department ?? '').toLowerCase().trim();
          final projects = (user != null &&
                  !user.isAdmin &&
                  currentDept.isNotEmpty)
              ? rawProjects
                  .where(
                    (p) =>
                        (p.department ?? '').toLowerCase().trim() ==
                        currentDept,
                  )
                  .toList()
              : rawProjects;
          if (projects.isEmpty) {
            return const EmptyStateView(
              title: 'No assigned projects',
              subtitle: 'Projects you are assigned to will appear here.',
              icon: Icons.folder_open_outlined,
            );
          }

          final now = DateTime.now();
          final todayStart = DateTime(now.year, now.month, now.day);
          bool isOverdue(ProjectModel p) {
            if (p.status.toLowerCase() == 'completed') return false;
            final d = p.deadline != null
                ? DateTime.tryParse(p.deadline!)?.toLocal()
                : null;
            return d != null && d.isBefore(todayStart);
          }

          final overdueCount = projects.where(isOverdue).length;

          String effectiveStatus(ProjectModel p) =>
              p.progress >= 100 ? 'completed' : 'in_progress';

          final statusCounts = <String, int>{};
          for (final p in projects) {
            final s = effectiveStatus(p);
            statusCounts[s] = (statusCounts[s] ?? 0) + 1;
          }

          final avgProgress = projects.isEmpty
              ? 0
              : (projects.fold<int>(0, (sum, p) => sum + p.progress) /
                      projects.length)
                  .round();

          final filters = <(String, String)>[
            ('all', 'All (${projects.length})'),
            ...statusCounts.entries.map((e) {
              final label = e.key
                  .replaceAll('_', ' ')
                  .split(' ')
                  .where((w) => w.isNotEmpty)
                  .map((w) => w[0].toUpperCase() + w.substring(1))
                  .join(' ');
              return (e.key, '$label (${e.value})');
            }),
            if (overdueCount > 0) ('overdue', 'Overdue ($overdueCount)'),
          ];

          final filtered = projects.where((p) {
            if (_selectedFilter == 'overdue') {
              if (!isOverdue(p)) return false;
            } else if (_selectedFilter != 'all' &&
                effectiveStatus(p) != _selectedFilter) {
              return false;
            }
            if (_searchQuery.isNotEmpty) {
              final q = _searchQuery.toLowerCase();
              return p.name.toLowerCase().contains(q) ||
                  (p.customerName ?? '').toLowerCase().contains(q);
            }
            return true;
          }).toList()
            ..sort((a, b) {
              final aDt = a.deadline != null
                  ? DateTime.tryParse(a.deadline!)
                  : null;
              final bDt = b.deadline != null
                  ? DateTime.tryParse(b.deadline!)
                  : null;
              if (aDt != null && bDt != null) {
                final cmp = bDt.compareTo(aDt);
                if (cmp != 0) return cmp;
              } else if (bDt != null) {
                return 1;
              } else if (aDt != null) {
                return -1;
              }
              return b.id.compareTo(a.id);
            });

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: (v) => setState(() => _searchQuery = v.trim()),
                  decoration: InputDecoration(
                    hintText: 'Search projects, clients...',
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
              SizedBox(
                height: 44,
                child: ListView.separated(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  scrollDirection: Axis.horizontal,
                  itemCount: filters.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, idx) {
                    final (key, label) = filters[idx];
                    final selected = _selectedFilter == key;
                    return GestureDetector(
                      onTap: () => setState(() => _selectedFilter = key),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color:
                              selected ? AppColors.primary : AppColors.surface,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color:
                                selected ? AppColors.primary : AppColors.border,
                          ),
                        ),
                        child: Text(
                          label,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: selected
                                ? Colors.white
                                : AppColors.textSecondary,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
                child: Row(
                  children: [
                    const Icon(
                      Icons.folder_outlined,
                      size: 14,
                      color: AppColors.textMuted,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${projects.length} Projects  •  $avgProgress% Avg Progress',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: AppColors.textMuted,
                            fontWeight: FontWeight.w500,
                          ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: filtered.isEmpty
                    ? const EmptyStateView(
                        title: 'No matching projects',
                        subtitle: 'Try a different search or status filter.',
                        icon: Icons.folder_open_outlined,
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, idx) {
                          final p = filtered[idx];
                          final matchedTasks = p.tasks.isNotEmpty
                              ? p.tasks
                              : allTasks
                                  .where(
                                    (t) =>
                                        (t.projectName ?? '')
                                            .toLowerCase()
                                            .trim() ==
                                        p.name.toLowerCase().trim(),
                                  )
                                  .toList();
                          final uniqueAssignees = <String, TaskModel>{};
                          for (final t in matchedTasks) {
                            final key =
                                (t.assigneeName ?? '').trim().toLowerCase();
                            if (key.isNotEmpty &&
                                !uniqueAssignees.containsKey(key)) {
                              uniqueAssignees[key] = t;
                            }
                          }
                          final avatars = uniqueAssignees.values.take(4).toList();
                          return Card(
                            child: InkWell(
                              borderRadius: BorderRadius.circular(16),
                              onTap: () =>
                                  context.push('/staff/projects/${p.id}'),
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            () {
                                              final client =
                                                  (p.customerName ?? 'INTERNAL')
                                                      .toUpperCase();
                                              final dept = (p.department ?? '')
                                                  .trim();
                                              return dept.isNotEmpty
                                                  ? '$client • ${dept[0].toUpperCase()}${dept.substring(1)}'
                                                  : client;
                                            }(),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                              color: AppColors.textMuted,
                                              letterSpacing: 0.4,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        StatusBadge(status: effectiveStatus(p)),
                                        if (isOverdue(p)) ...[
                                          const SizedBox(width: 6),
                                          const StatusBadge(status: 'Overdue'),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      p.name,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 15,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Row(
                                      children: [
                                        for (final t in avatars)
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              right: 4,
                                            ),
                                            child: CircleAvatar(
                                              radius: 10,
                                              backgroundColor:
                                                  AppColors.primaryDark,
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
                                              child: (t.assigneeAvatar !=
                                                          null &&
                                                      t.assigneeAvatar!
                                                          .isNotEmpty)
                                                  ? null
                                                  : Text(
                                                      (t.assigneeName ?? '')
                                                              .isNotEmpty
                                                          ? t.assigneeName![0]
                                                              .toUpperCase()
                                                          : 'P',
                                                      style: const TextStyle(
                                                        fontSize: 9,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        color: Colors.white,
                                                      ),
                                                    ),
                                            ),
                                          ),
                                        if (avatars.isEmpty)
                                          const CircleAvatar(
                                            radius: 10,
                                            backgroundColor:
                                                AppColors.primaryDark,
                                            child: Text(
                                              'P',
                                              style: TextStyle(
                                                fontSize: 9,
                                                fontWeight: FontWeight.w700,
                                                color: Colors.white,
                                              ),
                                            ),
                                          ),
                                        const SizedBox(width: 6),
                                        Text(
                                          p.tasksTotal > 0
                                              ? '${p.tasksCompleted} of ${p.tasksTotal} tasks done • ${p.progress}% complete'
                                              : '${p.progress}% complete',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: AppColors.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(999),
                                      child: LinearProgressIndicator(
                                        value: (p.progress.clamp(0, 100)) / 100,
                                        minHeight: 6,
                                        backgroundColor: AppColors.surfaceMuted,
                                        color: AppColors.primary,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          '${p.progress}% complete',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.textSecondary,
                                            fontFeatures: [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                        ),
                                        if (p.deadline != null)
                                          Text(
                                            'Due ${formatDisplayDate(p.deadline)}',
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: AppColors.textMuted,
                                            ),
                                          ),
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
    );
  }
}

class StaffProjectDetailScreen extends ConsumerStatefulWidget {
  const StaffProjectDetailScreen({super.key, required this.projectId});

  final int projectId;

  @override
  ConsumerState<StaffProjectDetailScreen> createState() =>
      _StaffProjectDetailScreenState();
}

class _StaffProjectDetailScreenState
    extends ConsumerState<StaffProjectDetailScreen> {
  Future<void> _openPostUpdateDialog() async {
    final titleCtrl = TextEditingController();
    final bodyCtrl = TextEditingController();
    final progressCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();
    bool saving = false;
    String? errorMsg;

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            12,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: AppColors.border,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Post Progress Update',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, size: 20),
                        onPressed:
                            saving ? null : () => Navigator.pop(ctx, false),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  FormErrorBanner(message: errorMsg),
                  TextFormField(
                    controller: titleCtrl,
                    decoration: InputDecoration(
                      labelText: 'Title *',
                      hintText: 'e.g. Phase 1 completed',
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
                    controller: bodyCtrl,
                    maxLines: 3,
                    decoration: InputDecoration(
                      labelText: 'Update Details *',
                      hintText: 'Share milestone progress or blockers...',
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
                    controller: progressCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: 'Progress % (optional)',
                      hintText: 'e.g. 85',
                      hintStyle: TextStyle(
                        color: AppColors.textMuted.withValues(alpha: 0.55),
                      ),
                      floatingLabelBehavior: FloatingLabelBehavior.always,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed:
                              saving ? null : () => Navigator.pop(ctx, false),
                          child: const Text('Cancel'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton(
                          onPressed: saving
                              ? null
                              : () async {
                                  if (!formKey.currentState!.validate()) return;
                                  setSheetState(() {
                                    saving = true;
                                    errorMsg = null;
                                  });
                                  try {
                                    await ref
                                        .read(staffRepositoryProvider)
                                        .createProjectUpdate(
                                          widget.projectId,
                                          title: titleCtrl.text.trim(),
                                          body: bodyCtrl.text.trim(),
                                          progress: int.tryParse(
                                            progressCtrl.text.trim(),
                                          ),
                                        );
                                    if (ctx.mounted) Navigator.pop(ctx, true);
                                  } catch (e) {
                                    setSheetState(() {
                                      saving = false;
                                      errorMsg = e.toString();
                                    });
                                  }
                                },
                          child: Text(saving ? 'Posting...' : 'Post'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    if (saved == true) {
      ref.invalidate(staffProjectDetailProvider(widget.projectId));
      ref.invalidate(staffProjectUpdatesProvider(widget.projectId));
      ref.invalidate(staffProjectsProvider);
    }
  }

  Future<void> _showAddTaskSheet(
    BuildContext context,
    ProjectModel project,
  ) async {
    final titleCtrl = TextEditingController();
    String priority = 'medium';
    DateTime? dueDate;
    bool saving = false;

    String fmtDate(DateTime d) =>
        '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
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
                  'Add Task to ${project.name}',
                  style: Theme.of(ctx)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(labelText: 'Task title *'),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: priority,
                        decoration:
                            const InputDecoration(labelText: 'Priority'),
                        items: const ['low', 'medium', 'high', 'urgent']
                            .map(
                              (p) => DropdownMenuItem(
                                value: p,
                                child: Text(p.toUpperCase()),
                              ),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setSheetState(() => priority = v);
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: InkWell(
                        onTap: () async {
                          final picked = await showDatePicker(
                            context: ctx,
                            initialDate: dueDate ?? DateTime.now(),
                            firstDate: DateTime(2020),
                            lastDate: DateTime(2035),
                          );
                          if (picked != null) {
                            setSheetState(() => dueDate = picked);
                          }
                        },
                        child: InputDecorator(
                          decoration: const InputDecoration(
                            labelText: 'Due date',
                            suffixIcon:
                                Icon(Icons.calendar_today_outlined, size: 16),
                          ),
                          child: Text(
                            dueDate != null ? fmtDate(dueDate!) : 'Not set',
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: saving
                      ? null
                      : () async {
                          final title = titleCtrl.text.trim();
                          if (title.isEmpty) return;
                          setSheetState(() => saving = true);
                          try {
                            await ref
                                .read(adminRepositoryProvider)
                                .createTask(
                                  title: title,
                                  projectId: project.id,
                                  priority: priority,
                                  dueDate: dueDate != null
                                      ? fmtDate(dueDate!)
                                      : null,
                                );
                            ref.invalidate(
                              staffTasksProvider(
                                (status: null, view: 'my_tasks'),
                              ),
                            );
                            ref.invalidate(
                              staffProjectDetailProvider(project.id),
                            );
                            if (ctx.mounted) Navigator.pop(ctx);
                            if (mounted) {
                              showAppSnackBar(this.context, 'Task added.');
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
                  child: Text(saving ? 'Adding...' : 'Add Task'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showEditProjectSheet(
    BuildContext context,
    ProjectModel project,
  ) async {
    final nameCtrl = TextEditingController(text: project.name);
    final clientCtrl = TextEditingController(text: project.customerName ?? '');
    final descCtrl = TextEditingController(text: project.description ?? '');
    const statuses = [
      'active',
      'in_progress',
      'on_hold',
      'in_review',
      'completed',
      'cancelled',
    ];
    String status = statuses.contains(project.status.toLowerCase())
        ? project.status.toLowerCase()
        : 'active';
    DateTime? startDate = project.startDate != null
        ? DateTime.tryParse(project.startDate!)?.toLocal()
        : null;
    DateTime? dueDate = project.deadline != null
        ? DateTime.tryParse(project.deadline!)?.toLocal()
        : null;
    bool saving = false;

    String fmtDate(DateTime d) =>
        '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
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
                  'Edit Project',
                  style: Theme.of(ctx)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Project title'),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: clientCtrl,
                        decoration:
                            const InputDecoration(labelText: 'Client / POC'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: status,
                        decoration: const InputDecoration(labelText: 'Status'),
                        items: statuses
                            .map(
                              (s) => DropdownMenuItem(
                                value: s,
                                child: Text(
                                  s.replaceAll('_', ' ').toUpperCase(),
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setSheetState(() => status = v);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: () async {
                          final picked = await showDatePicker(
                            context: ctx,
                            initialDate: startDate ?? DateTime.now(),
                            firstDate: DateTime(2020),
                            lastDate: DateTime(2035),
                          );
                          if (picked != null) {
                            setSheetState(() => startDate = picked);
                          }
                        },
                        child: InputDecorator(
                          decoration: const InputDecoration(
                            labelText: 'Start date',
                            suffixIcon:
                                Icon(Icons.calendar_today_outlined, size: 16),
                          ),
                          child: Text(
                            startDate != null ? fmtDate(startDate!) : 'Not set',
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: InkWell(
                        onTap: () async {
                          final picked = await showDatePicker(
                            context: ctx,
                            initialDate: dueDate ?? DateTime.now(),
                            firstDate: DateTime(2020),
                            lastDate: DateTime(2035),
                          );
                          if (picked != null) {
                            setSheetState(() => dueDate = picked);
                          }
                        },
                        child: InputDecorator(
                          decoration: const InputDecoration(
                            labelText: 'Due date',
                            suffixIcon:
                                Icon(Icons.calendar_today_outlined, size: 16),
                          ),
                          child: Text(
                            dueDate != null ? fmtDate(dueDate!) : 'Not set',
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: descCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'Description'),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: saving
                      ? null
                      : () async {
                          final title = nameCtrl.text.trim();
                          if (title.isEmpty) return;
                          setSheetState(() => saving = true);
                          try {
                            await ref
                                .read(adminRepositoryProvider)
                                .updateProject(project.id, {
                              'title': title,
                              'name': title,
                              'status': status,
                              if (clientCtrl.text.trim().isNotEmpty)
                                'client_name': clientCtrl.text.trim(),
                              'description': descCtrl.text.trim(),
                              if (startDate != null)
                                'start_date': fmtDate(startDate!),
                              if (dueDate != null) ...{
                                'due_date': fmtDate(dueDate!),
                                'deadline': fmtDate(dueDate!),
                              },
                            });
                            ref.invalidate(
                              staffProjectDetailProvider(project.id),
                            );
                            ref.invalidate(staffProjectsProvider);
                            if (ctx.mounted) Navigator.pop(ctx);
                            if (mounted) {
                              showAppSnackBar(this.context, 'Project updated.');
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
    final asyncProject =
        ref.watch(staffProjectDetailProvider(widget.projectId));
    final asyncUpdates =
        ref.watch(staffProjectUpdatesProvider(widget.projectId));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Project Detail'),
        actions: [
          asyncProject.maybeWhen(
            data: (project) {
              final user = ref.watch(authProvider).user;
              if (user == null || (!user.isAdmin && !user.isManager)) {
                return const SizedBox.shrink();
              }
              return IconButton(
                tooltip: 'Edit Project',
                icon: const Icon(Icons.edit_outlined),
                onPressed: () => _showEditProjectSheet(context, project),
              );
            },
            orElse: () => const SizedBox.shrink(),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(staffProjectDetailProvider(widget.projectId));
          ref.invalidate(staffProjectUpdatesProvider(widget.projectId));
        },
        child: asyncProject.when(
          loading: () => const LoadingView(),
          error: (e, _) => ErrorStateView(
            error: e,
            onRetry: () =>
                ref.invalidate(staffProjectDetailProvider(widget.projectId)),
          ),
          data: (project) {
            final updates =
                asyncUpdates.asData?.value ?? project.updates;
            final asyncAllTasks = ref.watch(
              staffTasksProvider((status: null, view: 'my_tasks')),
            );
            final projectTasks = (asyncAllTasks.asData?.value ?? [])
                .where(
                  (t) =>
                      (t.projectName ?? '').toLowerCase().trim() ==
                      project.name.toLowerCase().trim(),
                )
                .toList();

            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [
                        Color(0xFF07143D),
                        Color(0xFF0B1F5C),
                        Color(0xFF1E3A8A),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF0B1F5C).withValues(alpha: 0.24),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        (project.customerName ?? 'CLIENT').toUpperCase(),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Colors.white.withValues(alpha: 0.78),
                          letterSpacing: 0.6,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              project.name,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleLarge
                                  ?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                  ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          StatusBadge(
                            status: project.progress >= 100
                                ? 'completed'
                                : 'in_progress',
                            color: Colors.white,
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Deadline: ${formatDisplayDate(project.deadline)}',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: Colors.white.withValues(alpha: 0.8),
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
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Work',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              '${project.progress}%',
                              style: const TextStyle(
                                fontSize: 13,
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
                            value: (project.progress.clamp(0, 100)) / 100,
                            minHeight: 7,
                            backgroundColor: AppColors.surfaceMuted,
                            color: AppColors.primary,
                          ),
                        ),
                        const Divider(height: 24),
                        const Text(
                          'What we\'re delivering',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          (project.description != null &&
                                  project.description!.trim().isNotEmpty)
                              ? project.description!
                              : 'No project scope description added yet.',
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(
                                color: (project.description != null &&
                                        project.description!.trim().isNotEmpty)
                                    ? AppColors.textPrimary
                                    : AppColors.textMuted,
                                fontStyle: (project.description != null &&
                                        project.description!.trim().isNotEmpty)
                                    ? FontStyle.normal
                                    : FontStyle.italic,
                              ),
                        ),
                        const Divider(height: 24),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Project Updates',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            TextButton.icon(
                              onPressed: _openPostUpdateDialog,
                              icon: const Icon(Icons.add, size: 16),
                              label: const Text('Add update'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    SectionHeader(title: 'Tasks (${projectTasks.length})'),
                    TextButton.icon(
                      onPressed: () => StaffShellScreen.showNewTaskSheetGlobal(
                        context,
                        ref,
                        initialProjectId: project.id,
                        initialProjectName: project.name,
                      ),
                      icon: const Icon(Icons.add, size: 16),
                      label: const Text('Add task'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (projectTasks.isEmpty)
                  const EmptyStateView(
                    title: 'No tasks for this project',
                    subtitle: 'Tasks linked to this project will appear here.',
                    icon: Icons.task_alt_outlined,
                  )
                else
                  ...projectTasks.map(
                    (t) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Card(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () => context.push('/staff/tasks/${t.id}'),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  t.title,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        'TSK-${t.id.toString().padLeft(5, '0')} • ${t.priority}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: AppColors.textMuted,
                                        ),
                                      ),
                                    ),
                                    StatusBadge(status: t.status),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 18),
                const SectionHeader(title: 'Progress Updates'),
                const SizedBox(height: 8),
                if (updates.isEmpty)
                  const EmptyStateView(
                    title: 'No progress updates yet',
                    subtitle: 'Share project milestones and updates here.',
                    icon: Icons.timeline_outlined,
                  )
                else
                  ...updates.map(
                    (u) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Card(
                        child: ListTile(
                          title: Text(
                            u.title,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            '${u.body}\n'
                            '${u.authorName ?? 'Staff'} • ${formatDisplayDateTime(u.createdAt)}',
                          ),
                          isThreeLine: true,
                          trailing: IconButton(
                            icon: const Icon(
                              Icons.delete_outline,
                              color: AppColors.danger,
                            ),
                            onPressed: () async {
                              final ok = await showConfirmDialog(
                                context,
                                title: 'Delete Update',
                                message: 'Delete this project update?',
                                confirmLabel: 'Delete',
                                destructive: true,
                              );
                              if (!ok || !context.mounted) return;
                              await ref
                                  .read(staffRepositoryProvider)
                                  .deleteProjectUpdate(widget.projectId, u.id);
                              ref.invalidate(
                                staffProjectUpdatesProvider(widget.projectId),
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
      ),
    );
  }
}

