import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../staff/domain/staff_models.dart';
import '../data/admin_repository.dart';
import 'admin_task_pool_screen.dart';

final adminProjectsProvider = FutureProvider<List<ProjectModel>>((ref) {
  return ref.watch(adminRepositoryProvider).getProjects();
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
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final lookups = ref.read(adminLookupsProvider).asData?.value;
    int? customerId = lookups?.customers.firstOrNull?.id;

    final created = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Create Project'),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Project Name'),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Required' : null,
                ),
                const SizedBox(height: 10),
                if (lookups != null && lookups.customers.isNotEmpty) ...[
                  DropdownButtonFormField<int>(
                    initialValue: customerId,
                    decoration: const InputDecoration(labelText: 'Customer'),
                    items: lookups.customers
                        .map(
                          (c) => DropdownMenuItem(
                            value: c.id,
                            child: Text(c.name),
                          ),
                        )
                        .toList(),
                    onChanged: (v) => customerId = v,
                  ),
                  const SizedBox(height: 10),
                ],
                TextFormField(
                  controller: descCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'Description'),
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
                await ref.read(adminRepositoryProvider).createProject(
                      name: nameCtrl.text.trim(),
                      customerId: customerId,
                      description: descCtrl.text.trim(),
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
      ref.invalidate(adminProjectsProvider);
      ref.invalidate(adminLookupsProvider);
    }
  }

  Future<void> _openCreateTask(BuildContext context, WidgetRef ref) async {
    final formKey = GlobalKey<FormState>();
    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final lookups = ref.read(adminLookupsProvider).asData?.value;
    int? projectId = lookups?.projects.firstOrNull?.id;
    int? assigneeId = lookups?.staff.firstOrNull?.id;
    String priority = 'medium';

    final created = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Create Task'),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(labelText: 'Task Title'),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Required' : null,
                ),
                const SizedBox(height: 10),
                if (lookups != null && lookups.projects.isNotEmpty) ...[
                  DropdownButtonFormField<int>(
                    initialValue: projectId,
                    decoration: const InputDecoration(labelText: 'Project'),
                    items: lookups.projects
                        .map(
                          (p) => DropdownMenuItem(
                            value: p.id,
                            child: Text(p.name),
                          ),
                        )
                        .toList(),
                    onChanged: (v) => projectId = v,
                  ),
                  const SizedBox(height: 10),
                ],
                if (lookups != null && lookups.staff.isNotEmpty) ...[
                  DropdownButtonFormField<int>(
                    initialValue: assigneeId,
                    decoration: const InputDecoration(labelText: 'Assign To'),
                    items: lookups.staff
                        .map(
                          (s) => DropdownMenuItem(
                            value: s.id,
                            child: Text(s.name),
                          ),
                        )
                        .toList(),
                    onChanged: (v) => assigneeId = v,
                  ),
                  const SizedBox(height: 10),
                ],
                DropdownButtonFormField<String>(
                  initialValue: priority,
                  decoration: const InputDecoration(labelText: 'Priority'),
                  items: const [
                    DropdownMenuItem(value: 'low', child: Text('Low')),
                    DropdownMenuItem(value: 'medium', child: Text('Medium')),
                    DropdownMenuItem(value: 'high', child: Text('High')),
                    DropdownMenuItem(value: 'urgent', child: Text('Urgent')),
                  ],
                  onChanged: (v) => priority = v ?? 'medium',
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: descCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Description'),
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
                await ref.read(adminRepositoryProvider).createTask(
                      title: titleCtrl.text.trim(),
                      projectId: projectId,
                      assigneeId: assigneeId,
                      priority: priority,
                      description: descCtrl.text.trim(),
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
    if (created == true) ref.invalidate(adminTasksProvider);
  }
}

class _AdminProjectsTab extends ConsumerWidget {
  const _AdminProjectsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncProjects = ref.watch(adminProjectsProvider);
    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(adminProjectsProvider),
      child: asyncProjects.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorStateView(
          error: e,
          onRetry: () => ref.invalidate(adminProjectsProvider),
        ),
        data: (projects) {
          if (projects.isEmpty) {
            return const EmptyStateView(
              title: 'No projects yet',
              icon: Icons.folder_open_outlined,
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: projects.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, idx) {
              final p = projects[idx];
              return Card(
                child: ListTile(
                  onTap: () => context.push('/admin/projects/${p.id}'),
                  title: Text(
                    p.name,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    '${p.customerName ?? 'No client'} • ${p.progress}%',
                  ),
                  trailing: StatusBadge(status: p.status),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _AdminTasksTab extends ConsumerWidget {
  const _AdminTasksTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncTasks = ref.watch(adminTasksProvider);
    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(adminTasksProvider),
      child: asyncTasks.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorStateView(
          error: e,
          onRetry: () => ref.invalidate(adminTasksProvider),
        ),
        data: (tasks) {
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
              Expanded(
                child: tasks.isEmpty
                    ? const EmptyStateView(
                        title: 'No tasks yet',
                        icon: Icons.task_alt_outlined,
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: tasks.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, idx) {
              final t = tasks[idx];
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
          final saved = await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('Add Progress Update'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: titleCtrl,
                    decoration: const InputDecoration(labelText: 'Title'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: bodyCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(labelText: 'Details'),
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
                    await ref.read(adminRepositoryProvider).createProjectUpdate(
                          projectId,
                          title: titleCtrl.text.trim(),
                          body: bodyCtrl.text.trim(),
                        );
                    if (ctx.mounted) Navigator.of(ctx).pop(true);
                  },
                  child: const Text('Post'),
                ),
              ],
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
                            project.name,
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                        ),
                        StatusBadge(status: project.status),
                      ],
                    ),
                    const SizedBox(height: 8),
                    InfoRow(
                      label: 'Client',
                      value: project.customerName ?? '—',
                    ),
                    InfoRow(label: 'Progress', value: '${project.progress}%'),
                    InfoRow(
                      label: 'Deadline',
                      value: formatDisplayDate(project.deadline),
                    ),
                  ],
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
                            const SizedBox(height: 8),
                            InfoRow(
                              label: 'Project',
                              value: task.projectName ?? '—',
                            ),
                            InfoRow(
                              label: 'Assignee',
                              value: task.assigneeName ?? '—',
                            ),
                            InfoRow(label: 'Priority', value: task.priority),
                            const SizedBox(height: 10),
                            DropdownButtonFormField<String>(
                              initialValue: currentStatus,
                              menuMaxHeight: 240,
                              decoration:
                                  const InputDecoration(labelText: 'Status'),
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
                              onChanged: (v) async {
                                if (v == null || v == task.status) return;
                                await ref
                                    .read(adminRepositoryProvider)
                                    .updateTaskStatus(widget.taskId, v);
                                ref.invalidate(
                                  adminTaskDetailProvider(widget.taskId),
                                );
                                ref.invalidate(adminTasksProvider);
                              },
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

