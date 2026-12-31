import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/env.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../staff/domain/staff_models.dart';
import '../../staff/presentation/staff_shell.dart';
import '../../staff/presentation/staff_tasks_screen.dart';
import '../data/admin_repository.dart';
import '../domain/admin_models.dart';
import 'admin_task_pool_screen.dart';

final adminProjectsProvider = FutureProvider<List<ProjectModel>>((ref) {
  return ref.watch(adminRepositoryProvider).getProjects();
});

final _adminProjectLeadsProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) {
  return ref.watch(adminRepositoryProvider).getTeam();
});

final adminProjectDetailProvider =
    FutureProvider.family<ProjectModel, int>((ref, id) {
  return ref.watch(adminRepositoryProvider).getProject(id);
});

final adminTasksProvider = FutureProvider<List<TaskModel>>((ref) {
  return ref.watch(adminRepositoryProvider).getTasks();
});

final adminTaskDetailProvider =
    FutureProvider.family<TaskModel, int>((ref, id) {
  return ref.watch(adminRepositoryProvider).getTask(id);
});

class AdminOperationsScreen extends ConsumerStatefulWidget {
  const AdminOperationsScreen({super.key});

  @override
  ConsumerState<AdminOperationsScreen> createState() =>
      _AdminOperationsScreenState();
}

class _AdminOperationsScreenState extends ConsumerState<AdminOperationsScreen>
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
    final onProjects = _tabController.index == 0;

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 0,
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Projects'),
            Tab(text: 'Tasks'),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => onProjects
            ? _openCreateProject(context, ref)
            : _openCreateTask(context, ref),
        icon: const Icon(Icons.add),
        label: Text(onProjects ? 'New Project' : 'New Task'),
      ),
      body: TabBarView(
        controller: _tabController,
        children: const [
          _AdminProjectsTab(),
          _AdminTasksTab(),
        ],
      ),
    );
  }

  Future<void> _openCreateProject(BuildContext context, WidgetRef ref) async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => const AdminCreateProjectScreen(),
      ),
    );
    if (created == true) {
      ref.invalidate(adminProjectsProvider);
      ref.invalidate(adminLookupsProvider);
    }
  }

  Future<void> _openCreateTask(BuildContext context, WidgetRef ref) async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => const StaffCreateTaskScreen(isAdmin: true),
      ),
    );
    if (created == true) {
      ref.invalidate(adminTasksProvider);
    }
  }
}

class _AdminProjectsTab extends ConsumerStatefulWidget {
  const _AdminProjectsTab();

  @override
  ConsumerState<_AdminProjectsTab> createState() => _AdminProjectsTabState();
}

class _AdminProjectsTabState extends ConsumerState<_AdminProjectsTab> {
  String _statusFilter = 'active';
  String _departmentFilter = 'all';
  final _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final asyncProjects = ref.watch(adminProjectsProvider);
    final allTasks = ref.watch(adminTasksProvider).asData?.value ?? const [];
    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(adminProjectsProvider),
      child: asyncProjects.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorStateView(
          error: e,
          onRetry: () => ref.invalidate(adminProjectsProvider),
        ),
        data: (projects) {
          String effectiveStatus(ProjectModel p) {
            final s = p.status.toLowerCase();
            if (s == 'archived') return 'archived';
            if (s == 'completed' ||
                (p.tasksTotal > 0 && p.tasksCompleted >= p.tasksTotal)) {
              return 'completed';
            }
            return s;
          }

          final activeCount = projects.where((p) {
            final s = effectiveStatus(p);
            return s != 'completed' && s != 'archived';
          }).length;
          final completedCount = projects
              .where((p) => effectiveStatus(p) == 'completed')
              .length;
          final archivedCount = projects
              .where((p) => effectiveStatus(p) == 'archived')
              .length;

          final departments = projects
              .map((p) => (p.department ?? '').trim())
              .where((d) => d.isNotEmpty)
              .toSet()
              .toList()
            ..sort();

          final filtered = projects.where((p) {
            final s = effectiveStatus(p);
            if (_statusFilter == 'active' &&
                (s == 'completed' || s == 'archived')) {
              return false;
            }
            if (_statusFilter == 'completed' && s != 'completed') return false;
            if (_statusFilter == 'archived' && s != 'archived') return false;
            if (_departmentFilter != 'all' &&
                (p.department ?? '').toLowerCase() !=
                    _departmentFilter.toLowerCase()) {
              return false;
            }
            if (_query.isNotEmpty) {
              final q = _query.toLowerCase();
              final matchName = p.name.toLowerCase().contains(q);
              final matchClient =
                  (p.customerName ?? '').toLowerCase().contains(q);
              if (!matchName && !matchClient) return false;
            }
            return true;
          }).toList();

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Overview',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: _ProjectStatBox(
                              label: 'IN PROGRESS',
                              value: '$activeCount',
                              color: AppColors.primary,
                              bg: const Color(0xFFEEF2FF),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _ProjectStatBox(
                              label: 'COMPLETED',
                              value: '$completedCount',
                              color: AppColors.success,
                              bg: const Color(0xFFECFDF5),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _ProjectStatBox(
                              label: 'ARCHIVED',
                              value: '$archivedCount',
                              color: AppColors.textMuted,
                              bg: AppColors.surfaceMuted,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _FilterChipBtn(
                      label: 'Active $activeCount',
                      selected: _statusFilter == 'active',
                      onTap: () => setState(() => _statusFilter = 'active'),
                    ),
                    _FilterChipBtn(
                      label: 'Completed $completedCount',
                      selected: _statusFilter == 'completed',
                      onTap: () => setState(() => _statusFilter = 'completed'),
                    ),
                    _FilterChipBtn(
                      label: 'All ${projects.length}',
                      selected: _statusFilter == 'all',
                      onTap: () => setState(() => _statusFilter = 'all'),
                    ),
                    _FilterChipBtn(
                      label: 'Archived $archivedCount',
                      selected: _statusFilter == 'archived',
                      onTap: () => setState(() => _statusFilter = 'archived'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: TextField(
                      controller: _searchCtrl,
                      onChanged: (v) => setState(() => _query = v.trim()),
                      decoration: const InputDecoration(
                        hintText: 'Search project...',
                        prefixIcon: Icon(Icons.search, size: 18),
                        isDense: true,
                      ),
                    ),
                  ),
                  if (departments.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: InkWell(
                        onTap: () async {
                          final picked = await showModalBottomSheet<String>(
                            context: context,
                            shape: const RoundedRectangleBorder(
                              borderRadius: BorderRadius.vertical(
                                top: Radius.circular(20),
                              ),
                            ),
                            builder: (mCtx) => SafeArea(
                              child: ListView(
                                shrinkWrap: true,
                                children: [
                                  ListTile(
                                    title: const Text('All departments'),
                                    trailing: _departmentFilter == 'all'
                                        ? const Icon(
                                            Icons.check,
                                            color: AppColors.primary,
                                          )
                                        : null,
                                    onTap: () => Navigator.pop(mCtx, 'all'),
                                  ),
                                  ...departments.map(
                                    (d) => ListTile(
                                      title: Text(d),
                                      trailing: _departmentFilter == d
                                          ? const Icon(
                                              Icons.check,
                                              color: AppColors.primary,
                                            )
                                          : null,
                                      onTap: () => Navigator.pop(mCtx, d),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                          if (picked != null && mounted) {
                            setState(() => _departmentFilter = picked);
                          }
                        },
                        child: InputDecorator(
                          decoration: const InputDecoration(
                            isDense: true,
                            suffixIcon: Icon(Icons.keyboard_arrow_down),
                          ),
                          child: Text(
                            _departmentFilter == 'all'
                                ? 'All depts'
                                : _departmentFilter,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 12),
              if (filtered.isEmpty)
                const EmptyStateView(
                  title: 'No projects match filters',
                  icon: Icons.folder_open_outlined,
                )
              else
                ...filtered.map((p) {
                  final progress = (p.progress.clamp(0, 100)) / 100.0;
                  final seen = <String>{};
                  final avatars = <TaskModel>[];
                  for (final t in allTasks) {
                    if ((t.projectName ?? '').trim().toLowerCase() ==
                            p.name.trim().toLowerCase() &&
                        (t.assigneeName ?? '').trim().isNotEmpty) {
                      final key = t.assigneeName!.trim().toLowerCase();
                      if (seen.add(key)) {
                        avatars.add(t);
                        if (avatars.length >= 4) break;
                      }
                    }
                  }
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Card(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => context.push('/admin/projects/${p.id}'),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      p.name,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 15,
                                      ),
                                    ),
                                  ),
                                  StatusBadge(status: effectiveStatus(p)),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                [
                                  p.customerName ?? 'Internal',
                                  if ((p.department ?? '').isNotEmpty)
                                    p.department!,
                                ].join(' • '),
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textMuted,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  for (final t in avatars)
                                    Padding(
                                      padding: const EdgeInsets.only(right: 4),
                                      child: CircleAvatar(
                                        radius: 10,
                                        backgroundColor: AppColors.primaryDark,
                                        backgroundImage: (t.assigneeAvatar !=
                                                    null &&
                                                t.assigneeAvatar!.isNotEmpty)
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
                                                t.assigneeName![0]
                                                    .toUpperCase(),
                                                style: const TextStyle(
                                                  fontSize: 9,
                                                  fontWeight: FontWeight.w700,
                                                  color: Colors.white,
                                                ),
                                              ),
                                      ),
                                    ),
                                  if (avatars.isEmpty)
                                    const Padding(
                                      padding: EdgeInsets.only(right: 6),
                                      child: CircleAvatar(
                                        radius: 10,
                                        backgroundColor: AppColors.primaryDark,
                                        child: Text(
                                          'P',
                                          style: TextStyle(
                                            fontSize: 9,
                                            fontWeight: FontWeight.w700,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    )
                                  else
                                    const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(
                                      '${p.tasksCompleted}/${p.tasksTotal} tasks done',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    '${p.progress}%',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: LinearProgressIndicator(
                                  value: progress,
                                  minHeight: 6,
                                  backgroundColor: AppColors.surfaceMuted,
                                  valueColor: const AlwaysStoppedAnimation(
                                    AppColors.primary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }),
            ],
          );
        },
      ),
    );
  }
}

class _ProjectStatBox extends StatelessWidget {
  const _ProjectStatBox({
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
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterChipBtn extends StatelessWidget {
  const _FilterChipBtn({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => onTap(),
      ),
    );
  }
}

class _AdminTasksTab extends ConsumerStatefulWidget {
  const _AdminTasksTab();

  @override
  ConsumerState<_AdminTasksTab> createState() => _AdminTasksTabState();
}

class _AdminTasksTabState extends ConsumerState<_AdminTasksTab> {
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
    final asyncTasks = ref.watch(adminTasksProvider);
    const statuses = [
      ('all', 'All'),
      ('open', 'Open'),
      ('in_progress', 'In Progress'),
      ('in_review', 'In Review'),
      ('rework', 'Rework'),
      ('completed', 'Completed'),
      ('completed_today', 'Completed Today'),
    ];

    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(adminTasksProvider),
      child: asyncTasks.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorStateView(
          error: e,
          onRetry: () => ref.invalidate(adminTasksProvider),
        ),
        data: (tasks) {
          final now = DateTime.now();
          final filtered = tasks.where((t) {
            if (_statusFilter == 'completed_today') {
              if (t.status.toLowerCase() != 'completed') return false;
              final rawDate = t.completedAt ?? t.updatedAt;
              final dt = rawDate != null
                  ? DateTime.tryParse(rawDate)?.toLocal()
                  : null;
              if (dt == null ||
                  dt.year != now.year ||
                  dt.month != now.month ||
                  dt.day != now.day) {
                return false;
              }
            } else if (_statusFilter != 'all' &&
                t.status.toLowerCase() != _statusFilter) {
              return false;
            }
            if (_query.isNotEmpty) {
              final q = _query.toLowerCase();
              final matchTitle = t.title.toLowerCase().contains(q);
              final matchProject =
                  (t.projectName ?? '').toLowerCase().contains(q);
              final matchAssignee =
                  (t.assigneeName ?? '').toLowerCase().contains(q);
              if (!matchTitle && !matchProject && !matchAssignee) return false;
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
                      avatar: const Icon(Icons.workspaces_outlined, size: 16),
                      label: const Text('Task Pool & Team'),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const AdminTaskPoolScreen(),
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
                    hintText: 'Search tasks by title, project, assignee...',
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
                        title: 'No matching tasks',
                        icon: Icons.task_alt_outlined,
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: filtered.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, idx) {
              final t = filtered[idx];
              return Card(
                child: ListTile(
                  onTap: () => context.push('/admin/tasks/${t.id}'),
                  title: Text(
                    t.title,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    '${t.projectName ?? 'General'} • ${t.assigneeName ?? 'Unassigned'}',
                  ),
                  trailing: StatusBadge(status: t.status),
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

class AdminProjectDetailScreen extends ConsumerWidget {
  const AdminProjectDetailScreen({super.key, required this.projectId});

  final int projectId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncProject = ref.watch(adminProjectDetailProvider(projectId));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin Project Detail'),
        actions: [
          asyncProject.maybeWhen(
            data: (project) => IconButton(
              tooltip: 'Edit Project',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => _openEditProjectSheet(context, ref, project),
            ),
            orElse: () => const SizedBox.shrink(),
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline, color: AppColors.danger),
            onPressed: () async {
              final ok = await showConfirmDialog(
                context,
                title: 'Delete Project',
                message: 'Delete this project?',
                confirmLabel: 'Delete',
                destructive: true,
              );
              if (!ok || !context.mounted) return;
              await ref.read(adminRepositoryProvider).deleteProject(projectId);
              ref.invalidate(adminProjectsProvider);
              if (context.mounted) context.pop();
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final titleCtrl = TextEditingController();
          final bodyCtrl = TextEditingController();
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
                                'Add Progress Update',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.close, size: 20),
                              onPressed: saving
                                  ? null
                                  : () => Navigator.pop(ctx, false),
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
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Required'
                              : null,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: bodyCtrl,
                          maxLines: 3,
                          decoration: InputDecoration(
                            labelText: 'Details *',
                            hintText: 'Share milestone progress or blockers...',
                            hintStyle: TextStyle(
                              color: AppColors.textMuted.withValues(alpha: 0.55),
                            ),
                            floatingLabelBehavior: FloatingLabelBehavior.always,
                          ),
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Required'
                              : null,
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: saving
                                    ? null
                                    : () => Navigator.pop(ctx, false),
                                child: const Text('Cancel'),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: FilledButton(
                                onPressed: saving
                                    ? null
                                    : () async {
                                        if (!formKey.currentState!.validate()) {
                                          return;
                                        }
                                        setSheetState(() {
                                          saving = true;
                                          errorMsg = null;
                                        });
                                        try {
                                          await ref
                                              .read(adminRepositoryProvider)
                                              .createProjectUpdate(
                                                projectId,
                                                title: titleCtrl.text.trim(),
                                                body: bodyCtrl.text.trim(),
                                              );
                                          if (ctx.mounted) {
                                            Navigator.pop(ctx, true);
                                          }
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
            ref.invalidate(adminProjectDetailProvider(projectId));
          }
        },
        icon: const Icon(Icons.add_comment_outlined),
        label: const Text('Add Update'),
      ),
      body: asyncProject.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorStateView(
          error: e,
          onRetry: () => ref.invalidate(adminProjectDetailProvider(projectId)),
        ),
        data: (project) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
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
                          (project.customerName ?? 'INTERNAL').toUpperCase(),
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.6,
                          ),
                        ),
                      ),
                      StatusBadge(
                        status: (project.status.toLowerCase() != 'archived' &&
                                project.tasksTotal > 0 &&
                                project.tasksCompleted >= project.tasksTotal)
                            ? 'completed'
                            : project.status,
                        color: Colors.white,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    project.name,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Deadline: ${formatDisplayDate(project.deadline)}',
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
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
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          '${project.progress}% (${project.tasksCompleted}/${project.tasksTotal} tasks)',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: (project.progress.clamp(0, 100)) / 100.0,
                        minHeight: 7,
                        backgroundColor: AppColors.surfaceMuted,
                        valueColor: const AlwaysStoppedAnimation(
                          AppColors.primary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            const SectionHeader(title: 'Tasks'),
            const SizedBox(height: 8),
            if (project.tasks.isEmpty)
              const Text(
                'No tasks in this project.',
                style: TextStyle(color: AppColors.textMuted),
              )
            else
              ...project.tasks.map(
                (t) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Card(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => context.push('/admin/tasks/${t.id}'),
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
                            if ((t.assigneeName ?? '').isNotEmpty ||
                                (t.dueDate ?? '').isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Text(
                                [
                                  if ((t.assigneeName ?? '').isNotEmpty)
                                    t.assigneeName!,
                                  if ((t.dueDate ?? '').isNotEmpty)
                                    'Due ${formatDisplayDate(t.dueDate)}',
                                ].join(' • '),
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textMuted,
                                ),
                              ),
                            ],
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                StatusBadge(status: t.priority),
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
            const SizedBox(height: 16),
            const SectionHeader(title: 'Updates'),
            const SizedBox(height: 8),
            if (project.updates.isEmpty)
              const Text(
                'No updates yet.',
                style: TextStyle(color: AppColors.textMuted),
              )
            else
              ...project.updates.map(
                (u) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Card(
                    child: ListTile(
                      title: Text(u.title),
                      subtitle: Text(
                        '${u.body}\n${formatDisplayDateTime(u.createdAt)}',
                      ),
                      isThreeLine: true,
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline, size: 18),
                        onPressed: () async {
                          await ref
                              .read(adminRepositoryProvider)
                              .deleteProjectUpdate(projectId, u.id);
                          ref.invalidate(adminProjectDetailProvider(projectId));
                        },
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

  Future<void> _openEditProjectSheet(
    BuildContext context,
    WidgetRef ref,
    ProjectModel project,
  ) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => AdminCreateProjectScreen(initialProject: project),
      ),
    );
    if (saved == true) {
      ref.invalidate(adminProjectDetailProvider(projectId));
      ref.invalidate(adminProjectsProvider);
    }
  }
}

class AdminTaskDetailScreen extends ConsumerStatefulWidget {
  const AdminTaskDetailScreen({super.key, required this.taskId});

  final int taskId;

  @override
  ConsumerState<AdminTaskDetailScreen> createState() =>
      _AdminTaskDetailScreenState();
}

class _AdminTaskDetailScreenState extends ConsumerState<AdminTaskDetailScreen> {
  final _commentCtrl = TextEditingController();
  final _subtaskCtrl = TextEditingController();

  @override
  void dispose() {
    _commentCtrl.dispose();
    _subtaskCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final asyncTask = ref.watch(adminTaskDetailProvider(widget.taskId));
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

    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin Task Detail'),
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_outline, color: AppColors.danger),
            onPressed: () async {
              final ok = await showConfirmDialog(
                context,
                title: 'Delete Task',
                message: 'Delete this task?',
                confirmLabel: 'Delete',
                destructive: true,
              );
              if (!ok || !context.mounted) return;
              await ref
                  .read(adminRepositoryProvider)
                  .deleteTask(widget.taskId);
              ref.invalidate(adminTasksProvider);
              if (context.mounted) context.pop();
            },
          ),
        ],
      ),
      body: asyncTask.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorStateView(
          error: e,
          onRetry: () => ref.invalidate(adminTaskDetailProvider(widget.taskId)),
        ),
        data: (task) {
          final currentStatus =
              statuses.contains(task.status) ? task.status : 'open';
          return Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Container(
                      width: double.infinity,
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
                              Text(
                                'TSK-${task.id.toString().padLeft(5, '0')}',
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              if ((task.projectName ?? '').isNotEmpty) ...[
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(
                                        alpha: 0.16,
                                      ),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      task.projectName!,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            task.title,
                            style: Theme.of(context)
                                .textTheme
                                .titleLarge
                                ?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                ),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            children: [
                              StatusBadge(status: task.priority),
                              StatusBadge(status: task.status),
                            ],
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
                              children: [
                                CircleAvatar(
                                  radius: 14,
                                  backgroundColor: AppColors.primaryDark,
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
                                          (task.assigneeName ?? 'U').isNotEmpty
                                              ? (task.assigneeName ?? 'U')[0]
                                                  .toUpperCase()
                                              : 'U',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    task.assigneeName ?? 'Unassigned',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                if ((task.dueDate ?? '').isNotEmpty)
                                  Text(
                                    'Due ${formatDisplayDate(task.dueDate)}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.textMuted,
                                    ),
                                  ),
                              ],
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
                                  builder: (mCtx) => SafeArea(
                                    child: ListView(
                                      shrinkWrap: true,
                                      children: statuses
                                          .map(
                                            (s) => ListTile(
                                              title: Text(
                                                s
                                                    .replaceAll('_', ' ')
                                                    .toUpperCase(),
                                              ),
                                              trailing: currentStatus == s
                                                  ? const Icon(
                                                      Icons.check,
                                                      color: AppColors.primary,
                                                    )
                                                  : null,
                                              onTap: () =>
                                                  Navigator.pop(mCtx, s),
                                            ),
                                          )
                                          .toList(),
                                    ),
                                  ),
                                );
                                if (picked == null || picked == task.status) {
                                  return;
                                }
                                await ref
                                    .read(adminRepositoryProvider)
                                    .updateTaskStatus(widget.taskId, picked);
                                ref.invalidate(
                                  adminTaskDetailProvider(widget.taskId),
                                );
                                ref.invalidate(adminTasksProvider);
                              },
                              child: InputDecorator(
                                decoration: const InputDecoration(
                                  labelText: 'Status',
                                  suffixIcon: Icon(Icons.keyboard_arrow_down),
                                ),
                                child: Text(
                                  currentStatus
                                      .replaceAll('_', ' ')
                                      .toUpperCase(),
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              children: [
                                OutlinedButton.icon(
                                  onPressed: () async {
                                    final ctrl = TextEditingController();
                                    final reason = await showDialog<String>(
                                      context: context,
                                      builder: (dCtx) => AlertDialog(
                                        title: const Text('Escalate Task'),
                                        content: TextField(
                                          controller: ctrl,
                                          decoration: const InputDecoration(
                                            hintText: 'Reason for escalation...',
                                          ),
                                        ),
                                        actions: [
                                          TextButton(
                                            onPressed: () =>
                                                Navigator.pop(dCtx),
                                            child: const Text('Cancel'),
                                          ),
                                          FilledButton(
                                            onPressed: () => Navigator.pop(
                                              dCtx,
                                              ctrl.text.trim(),
                                            ),
                                            child: const Text('Escalate'),
                                          ),
                                        ],
                                      ),
                                    );
                                    Future.delayed(
                                      const Duration(milliseconds: 300),
                                      ctrl.dispose,
                                    );
                                    if (reason == null || reason.isEmpty) {
                                      return;
                                    }
                                    await ref
                                        .read(adminRepositoryProvider)
                                        .escalateTask(widget.taskId, reason);
                                    ref.invalidate(
                                      adminTaskDetailProvider(widget.taskId),
                                    );
                                    if (context.mounted) {
                                      showAppSnackBar(
                                        context,
                                        'Task escalated.',
                                      );
                                    }
                                  },
                                  icon: const Icon(
                                    Icons.priority_high,
                                    size: 16,
                                  ),
                                  label: const Text('Escalate'),
                                ),
                                OutlinedButton.icon(
                                  onPressed: () async {
                                    final ctrl = TextEditingController();
                                    final notes = await showDialog<String>(
                                      context: context,
                                      builder: (dCtx) => AlertDialog(
                                        title: const Text('Request Rework'),
                                        content: TextField(
                                          controller: ctrl,
                                          decoration: const InputDecoration(
                                            hintText: 'Rework notes...',
                                          ),
                                        ),
                                        actions: [
                                          TextButton(
                                            onPressed: () =>
                                                Navigator.pop(dCtx),
                                            child: const Text('Cancel'),
                                          ),
                                          FilledButton(
                                            onPressed: () => Navigator.pop(
                                              dCtx,
                                              ctrl.text.trim(),
                                            ),
                                            child: const Text('Send Rework'),
                                          ),
                                        ],
                                      ),
                                    );
                                    Future.delayed(
                                      const Duration(milliseconds: 300),
                                      ctrl.dispose,
                                    );
                                    if (notes == null || notes.isEmpty) return;
                                    await ref
                                        .read(adminRepositoryProvider)
                                        .reworkTask(widget.taskId, notes);
                                    ref.invalidate(
                                      adminTaskDetailProvider(widget.taskId),
                                    );
                                    if (context.mounted) {
                                      showAppSnackBar(
                                        context,
                                        'Sent for rework.',
                                      );
                                    }
                                  },
                                  icon: const Icon(Icons.replay, size: 16),
                                  label: const Text('Rework'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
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
                                  .read(adminRepositoryProvider)
                                  .createTaskSubtask(widget.taskId, title);
                              _subtaskCtrl.clear();
                              ref.invalidate(
                                adminTaskDetailProvider(widget.taskId),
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
                            await ref
                                .read(adminRepositoryProvider)
                                .toggleTaskSubtask(widget.taskId, s.id, v);
                            ref.invalidate(
                              adminTaskDetailProvider(widget.taskId),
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
                                  .read(adminRepositoryProvider)
                                  .deleteTaskSubtask(widget.taskId, s.id);
                              ref.invalidate(
                                adminTaskDetailProvider(widget.taskId),
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    const SectionHeader(title: 'Comments'),
                    const SizedBox(height: 8),
                    ...task.comments.map(
                      (c) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Card(
                          child: ListTile(
                            title: Text(c.authorName ?? 'User'),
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
                            hintText: 'Add comment...',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        onPressed: () async {
                          if (_commentCtrl.text.trim().isEmpty) return;
                          await ref
                              .read(adminRepositoryProvider)
                              .addTaskComment(
                                widget.taskId,
                                _commentCtrl.text.trim(),
                              );
                          _commentCtrl.clear();
                          ref.invalidate(
                            adminTaskDetailProvider(widget.taskId),
                          );
                        },
                        icon: const Icon(Icons.send),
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

class AdminCreateProjectScreen extends ConsumerStatefulWidget {
  const AdminCreateProjectScreen({super.key, this.initialProject});

  final ProjectModel? initialProject;

  @override
  ConsumerState<AdminCreateProjectScreen> createState() =>
      _AdminCreateProjectScreenState();
}

class _AdminCreateProjectScreenState
    extends ConsumerState<AdminCreateProjectScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleCtrl = TextEditingController();
  final _dealValueCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  String _projectType = 'in_house';
  int? _clientId;
  String _clientName = 'Select client...';
  String? _department;
  String _departmentLabel = 'Select department...';
  int? _leadId;
  String? _leadName;
  DateTime? _startDate;
  DateTime? _dueDate;
  String _accentColor = 'indigo';
  String _status = 'active';
  bool _saving = false;
  String? _error;

  bool get _isEdit => widget.initialProject != null;

  @override
  void initState() {
    super.initState();
    final p = widget.initialProject;
    if (p != null) {
      _titleCtrl.text = p.name;
      _descCtrl.text = p.description ?? '';
      if ((p.customerName ?? '').trim().isNotEmpty) {
        _projectType = 'client';
        _clientName = p.customerName!.trim();
      }
      if ((p.department ?? '').trim().isNotEmpty) {
        _department = p.department!.trim().toLowerCase();
        _departmentLabel = p.department!
            .trim()
            .split(' ')
            .where((w) => w.isNotEmpty)
            .map((w) => w[0].toUpperCase() + w.substring(1))
            .join(' ');
      }
      if (p.startDate != null) {
        _startDate = DateTime.tryParse(p.startDate!);
      }
      if (p.deadline != null) {
        _dueDate = DateTime.tryParse(p.deadline!);
      }
      final s = p.status.toLowerCase();
      if (const ['active', 'in_progress', 'completed', 'archived']
          .contains(s)) {
        _status = s;
      }
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _dealValueCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  String _fmtDate(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> _pickClient() async {
    final customers = ref.read(adminLookupsProvider).asData?.value.customers ??
        const <LookupOption>[];
    final searchCtrl = TextEditingController();
    final picked = await showModalBottomSheet<LookupOption>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (mCtx) => StatefulBuilder(
        builder: (mCtx, setPickState) {
          final q = searchCtrl.text.trim().toLowerCase();
          final filtered = q.isEmpty
              ? customers
              : customers
                  .where((c) => c.name.toLowerCase().contains(q))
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
                      hintText: 'Search client...',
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
                      return ListTile(
                        title: Text(c.name),
                        trailing: c.id == _clientId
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
        _clientId = picked.id;
        _clientName = picked.name;
      });
    }
  }

  Future<void> _pickDepartment() async {
    const depts = [
      ('accounting & legal', 'Accounting & Legal'),
      ('development', 'Development'),
      ('e-commerce', 'E-Commerce'),
      ('hr', 'HR'),
      ('marketing', 'Marketing'),
      ('performance', 'Performance'),
      ('sales', 'Sales'),
    ];
    final picked = await showModalBottomSheet<(String, String)>(
      context: context,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (mCtx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: depts
              .map(
                (d) => ListTile(
                  title: Text(d.$2),
                  trailing: _department == d.$1
                      ? const Icon(Icons.check, color: AppColors.primary)
                      : null,
                  onTap: () => Navigator.pop(mCtx, d),
                ),
              )
              .toList(),
        ),
      ),
    );
    if (picked != null && mounted) {
      setState(() {
        _department = picked.$1;
        _departmentLabel = picked.$2;
        _leadId = null;
        _leadName = null;
      });
    }
  }

  String _titleCase(String raw) {
    return raw
        .replaceAll('_', ' ')
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .map(
          (w) => w
              .split('/')
              .map(
                (p) => p.isEmpty
                    ? p
                    : p[0].toUpperCase() + p.substring(1).toLowerCase(),
              )
              .join('/'),
        )
        .join(' ');
  }

  Future<void> _pickLead() async {
    final searchCtrl = TextEditingController();
    var deptFilter = _department ?? 'all';
    final picked = await showModalBottomSheet<(int, String)>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (pCtx) => Consumer(
        builder: (pCtx, pRef, _) => StatefulBuilder(
          builder: (pCtx, setPickState) {
            final allTeam = pRef.watch(_adminProjectLeadsProvider).maybeWhen(
                  data: (m) => m,
                  orElse: () => const <Map<String, dynamic>>[],
                );
            final depts = allTeam
                .map((s) => (s['department'] ?? '').toString().trim())
                .where((d) => d.isNotEmpty)
                .toSet()
                .toList()
              ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
            final list = deptFilter == 'all'
                ? allTeam
                : allTeam.where((s) {
                    final d = (s['department'] ?? '')
                        .toString()
                        .toLowerCase()
                        .trim();
                    return d == deptFilter.toLowerCase().trim();
                  }).toList();
            final q = searchCtrl.text.trim().toLowerCase();
            final filtered = q.isEmpty
                ? list
                : list
                    .where(
                      (s) => (s['name'] ?? '')
                          .toString()
                          .toLowerCase()
                          .contains(q),
                    )
                    .toList();
            return SizedBox(
              height: MediaQuery.of(pCtx).size.height * 0.6,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                    child: TextField(
                      controller: searchCtrl,
                      onChanged: (_) => setPickState(() {}),
                      decoration: const InputDecoration(
                        hintText: 'Search project lead...',
                        prefixIcon: Icon(Icons.search, size: 18),
                        isDense: true,
                      ),
                    ),
                  ),
                  if (depts.isNotEmpty)
                    SizedBox(
                      height: 40,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ChoiceChip(
                              label: const Text('All'),
                              selected: deptFilter == 'all',
                              onSelected: (_) =>
                                  setPickState(() => deptFilter = 'all'),
                            ),
                          ),
                          ...depts.map((d) {
                            final key = d.toLowerCase();
                            return Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: ChoiceChip(
                                label: Text(_titleCase(d)),
                                selected: deptFilter.toLowerCase() == key,
                                onSelected: (_) =>
                                    setPickState(() => deptFilter = key),
                              ),
                            );
                          }),
                        ],
                      ),
                    ),
                  const SizedBox(height: 4),
                  Expanded(
                    child: ListView(
                      children: [
                        ListTile(
                          leading: const CircleAvatar(
                            radius: 16,
                            child: Icon(Icons.person_off_outlined, size: 16),
                          ),
                          title: const Text('Unassigned'),
                          onTap: () => Navigator.pop(pCtx, (-1, '')),
                        ),
                        ...filtered.map((s) {
                          final id = (s['id'] as num?)?.toInt() ?? 0;
                          final name = (s['name'] ?? 'Member').toString();
                          final rawRole = (s['designation'] ??
                                  s['department'] ??
                                  s['role'] ??
                                  '')
                              .toString()
                              .trim();
                          final role = _titleCase(rawRole);
                          final avatar =
                              (s['avatar_url'] ?? s['avatar'] ?? '').toString();
                          return ListTile(
                            leading: CircleAvatar(
                              radius: 16,
                              backgroundImage: avatar.isNotEmpty
                                  ? CachedNetworkImageProvider(
                                      Env.resolveUrl(avatar),
                                    )
                                  : null,
                              child: avatar.isEmpty
                                  ? Text(name[0].toUpperCase())
                                  : null,
                            ),
                            title: Text(name),
                            subtitle: role.isNotEmpty
                                ? Text(
                                    role,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.textMuted,
                                    ),
                                  )
                                : null,
                            trailing: _leadId == id
                                ? const Icon(
                                    Icons.check,
                                    color: AppColors.primary,
                                  )
                                : null,
                            onTap: () => Navigator.pop(pCtx, (id, name)),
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
    if (picked != null && mounted) {
      setState(() {
        if (picked.$1 == -1) {
          _leadId = null;
          _leadName = null;
        } else {
          _leadId = picked.$1;
          _leadName = picked.$2;
        }
      });
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (!_isEdit && _projectType == 'client' && _clientId == null) {
      setState(() => _error = 'Please select a client.');
      return;
    }
    if (_department == null) {
      setState(() => _error = 'Please select a department.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      if (_isEdit) {
        await ref
            .read(adminRepositoryProvider)
            .updateProject(widget.initialProject!.id, {
          'title': _titleCtrl.text.trim(),
          'name': _titleCtrl.text.trim(),
          'project_type': _projectType,
          'type': _projectType,
          if (_projectType == 'client' && _clientId != null)
            'customer_id': _clientId,
          if (_projectType == 'client' &&
              (double.tryParse(_dealValueCtrl.text.trim()) ?? 0) > 0)
            'deal_value': double.parse(_dealValueCtrl.text.trim()),
          'department': _department,
          if (_leadId != null) ...{
            'lead_id': _leadId,
            'project_lead_id': _leadId,
          },
          if (_startDate != null) 'start_date': _fmtDate(_startDate!),
          if (_dueDate != null) ...{
            'deadline': _fmtDate(_dueDate!),
            'due_date': _fmtDate(_dueDate!),
          },
          'accent_color': _accentColor,
          'color': _accentColor,
          'status': _status,
          'description': _descCtrl.text.trim(),
        });
      } else {
        await ref.read(adminRepositoryProvider).createProject(
              name: _titleCtrl.text.trim(),
              projectType: _projectType,
              customerId: _projectType == 'client' ? _clientId : null,
              dealValue: _projectType == 'client'
                  ? double.tryParse(_dealValueCtrl.text.trim())
                  : null,
              department: _department,
              leadId: _leadId,
              startDate: _startDate != null ? _fmtDate(_startDate!) : null,
              deadline: _dueDate != null ? _fmtDate(_dueDate!) : null,
              accentColor: _accentColor,
              description: _descCtrl.text.trim(),
            );
      }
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
      appBar: AppBar(title: Text(_isEdit ? 'Edit Project' : 'New Project')),
      bottomNavigationBar: StickyFormBottomBar(
        submitLabel: _isEdit ? 'Save Changes' : 'Create project',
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
                    const Text(
                      'Project type *',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: _projectType == 'in_house'
                              ? FilledButton(
                                  onPressed: () =>
                                      setState(() => _projectType = 'in_house'),
                                  child: const Text('In-house project'),
                                )
                              : OutlinedButton(
                                  onPressed: () =>
                                      setState(() => _projectType = 'in_house'),
                                  child: const Text('In-house project'),
                                ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _projectType == 'client'
                              ? FilledButton(
                                  onPressed: () =>
                                      setState(() => _projectType = 'client'),
                                  child: const Text('Client project'),
                                )
                              : OutlinedButton(
                                  onPressed: () =>
                                      setState(() => _projectType = 'client'),
                                  child: const Text('Client project'),
                                ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _titleCtrl,
                      decoration: InputDecoration(
                        labelText: 'Project title *',
                        hintText: 'e.g. Apex Diagnostics — SEO & Website',
                        hintStyle: TextStyle(
                          color: AppColors.textMuted.withValues(alpha: 0.55),
                        ),
                        floatingLabelBehavior: FloatingLabelBehavior.always,
                      ),
                      validator: (v) =>
                          (v == null || v.trim().isEmpty) ? 'Required' : null,
                    ),
                    if (_projectType == 'client') ...[
                      const SizedBox(height: 12),
                      InkWell(
                        onTap: _pickClient,
                        child: InputDecorator(
                          decoration: const InputDecoration(
                            labelText: 'Client *',
                            suffixIcon: Icon(Icons.keyboard_arrow_down),
                          ),
                          child: Text(
                            _clientName,
                            style: TextStyle(
                              color: _clientId == null
                                  ? AppColors.textMuted
                                  : AppColors.textPrimary,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _dealValueCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(
                          labelText: 'Deal Value (₹)',
                          hintText: 'e.g. 75000',
                          hintStyle: TextStyle(
                            color: AppColors.textMuted.withValues(alpha: 0.55),
                          ),
                          floatingLabelBehavior: FloatingLabelBehavior.always,
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    InkWell(
                      onTap: _pickDepartment,
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'Department *',
                          suffixIcon: Icon(Icons.keyboard_arrow_down),
                        ),
                        child: Text(
                          _departmentLabel,
                          style: TextStyle(
                            color: _department == null
                                ? AppColors.textMuted
                                : AppColors.textPrimary,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    InkWell(
                      onTap: _pickLead,
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'Project Lead',
                          suffixIcon: Icon(Icons.keyboard_arrow_down),
                        ),
                        child: Text(
                          _leadName ?? 'Select project lead...',
                          style: TextStyle(
                            color: _leadName == null
                                ? AppColors.textMuted
                                : AppColors.textPrimary,
                          ),
                        ),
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
                                initialDate: _startDate ?? DateTime.now(),
                                firstDate: DateTime(2020),
                                lastDate: DateTime(2035),
                              );
                              if (d != null) setState(() => _startDate = d);
                            },
                            child: InputDecorator(
                              decoration: const InputDecoration(
                                labelText: 'Start date',
                                suffixIcon: Icon(
                                  Icons.calendar_today_outlined,
                                  size: 16,
                                ),
                              ),
                              child: Text(
                                _startDate != null
                                    ? _fmtDate(_startDate!)
                                    : 'mm/dd/yyyy',
                                style: TextStyle(
                                  color: _startDate == null
                                      ? AppColors.textMuted
                                      : AppColors.textPrimary,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: InkWell(
                            onTap: () async {
                              final d = await showDatePicker(
                                context: context,
                                initialDate: _dueDate ?? DateTime.now(),
                                firstDate: DateTime(2020),
                                lastDate: DateTime(2035),
                              );
                              if (d != null) setState(() => _dueDate = d);
                            },
                            child: InputDecorator(
                              decoration: const InputDecoration(
                                labelText: 'Due date',
                                suffixIcon: Icon(
                                  Icons.calendar_today_outlined,
                                  size: 16,
                                ),
                              ),
                              child: Text(
                                _dueDate != null
                                    ? _fmtDate(_dueDate!)
                                    : 'mm/dd/yyyy',
                                style: TextStyle(
                                  color: _dueDate == null
                                      ? AppColors.textMuted
                                      : AppColors.textPrimary,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    AppPickerField<String>(
                      value: _accentColor,
                      labelText: 'Accent color',
                      options: const [
                        AppPickerOption(value: 'indigo', label: 'indigo'),
                        AppPickerOption(value: 'violet', label: 'violet'),
                        AppPickerOption(value: 'emerald', label: 'emerald'),
                        AppPickerOption(value: 'amber', label: 'amber'),
                        AppPickerOption(value: 'rose', label: 'rose'),
                        AppPickerOption(value: 'sky', label: 'sky'),
                      ],
                      onSelected: (v) => setState(() => _accentColor = v),
                    ),
                    if (_isEdit) ...[
                      const SizedBox(height: 12),
                      AppPickerField<String>(
                        value: _status,
                        labelText: 'Status',
                        options: const [
                          AppPickerOption(value: 'active', label: 'Active'),
                          AppPickerOption(
                            value: 'in_progress',
                            label: 'In Progress',
                          ),
                          AppPickerOption(
                            value: 'completed',
                            label: 'Completed',
                          ),
                          AppPickerOption(value: 'archived', label: 'Archived'),
                        ],
                        onSelected: (v) => setState(() => _status = v),
                      ),
                    ],
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _descCtrl,
                      maxLines: 3,
                      decoration: InputDecoration(
                        labelText: "What we're delivering (Description)",
                        hintText: 'Scope, key deliverables, or client notes...',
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
          ],
        ),
      ),
    );
  }
}

