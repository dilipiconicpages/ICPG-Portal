import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/env.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../data/admin_repository.dart';

final _adminTaskPoolProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, String>((ref, tab) {
  return ref.watch(adminRepositoryProvider).getTaskPool(tab: tab);
});

final _adminTeamProvider = FutureProvider.autoDispose
    .family<List<Map<String, dynamic>>, String>((ref, search) {
  return ref
      .watch(adminRepositoryProvider)
      .getTeam(search: search.isEmpty ? null : search);
});

final _adminTeamMemberTasksProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, int>((ref, userId) {
  return ref.watch(adminRepositoryProvider).getTeamMemberTasks(userId);
});

class AdminTaskPoolScreen extends ConsumerStatefulWidget {
  const AdminTaskPoolScreen({super.key});

  @override
  ConsumerState<AdminTaskPoolScreen> createState() =>
      _AdminTaskPoolScreenState();
}

class _AdminTaskPoolScreenState extends ConsumerState<AdminTaskPoolScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  String _poolTab = 'team';
  final _teamSearchCtrl = TextEditingController();
  String _teamSearch = '';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _teamSearchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Task Pool & Team'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Task Pool'),
            Tab(text: 'Team Workload'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildTaskPoolTab(),
          _buildTeamWorkloadTab(),
        ],
      ),
    );
  }

  Widget _buildTaskPoolTab() {
    final poolAsync = ref.watch(_adminTaskPoolProvider(_poolTab));
    const tabs = [
      ('team', 'Team'),
      ('my', 'My Tasks'),
      ('created', 'Created'),
      ('overdue', 'Overdue'),
      ('daily', 'Daily'),
    ];

    return Column(
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
          child: Row(
            children: tabs.map((t) {
              final selected = _poolTab == t.$1;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(t.$2),
                  selected: selected,
                  onSelected: (_) => setState(() => _poolTab = t.$1),
                ),
              );
            }).toList(),
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () async =>
                ref.invalidate(_adminTaskPoolProvider(_poolTab)),
            child: poolAsync.when(
              loading: () => const LoadingView(),
              error: (e, _) => ErrorStateView(
                error: e,
                onRetry: () => ref.invalidate(_adminTaskPoolProvider(_poolTab)),
              ),
              data: (data) {
                final tasksObj = data['tasks'] is Map
                    ? Map<String, dynamic>.from(data['tasks'] as Map)
                    : <String, dynamic>{};
                final items = (tasksObj['items'] as List?)
                        ?.whereType<Map>()
                        .map((e) => Map<String, dynamic>.from(e))
                        .toList() ??
                    const <Map<String, dynamic>>[];

                if (items.isEmpty) {
                  return const EmptyStateView(
                    icon: Icons.task_alt_outlined,
                    title: 'No tasks in this pool',
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final t = items[index];
                    return _TaskPoolCard(
                      task: t,
                      onActionDone: () =>
                          ref.invalidate(_adminTaskPoolProvider(_poolTab)),
                    );
                  },
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTeamWorkloadTab() {
    final teamAsync = ref.watch(_adminTeamProvider(_teamSearch));

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: TextField(
            controller: _teamSearchCtrl,
            onChanged: (v) => setState(() => _teamSearch = v.trim()),
            decoration: const InputDecoration(
              hintText: 'Search team member...',
              prefixIcon: Icon(Icons.search, size: 18),
              isDense: true,
            ),
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () async =>
                ref.invalidate(_adminTeamProvider(_teamSearch)),
            child: teamAsync.when(
              loading: () => const LoadingView(),
              error: (e, _) => ErrorStateView(
                error: e,
                onRetry: () => ref.invalidate(_adminTeamProvider(_teamSearch)),
              ),
              data: (members) {
                if (members.isEmpty) {
                  return const EmptyStateView(
                    icon: Icons.people_outline,
                    title: 'No team members found',
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: members.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final m = members[index];
                    final id = (m['id'] as num?)?.toInt() ?? 0;
                    final name = (m['name'] ?? 'Member').toString();
                    final dept = (m['department'] ?? '').toString();
                    final avatar = (m['avatar_url'] ?? m['avatar'] ?? '').toString();
                    final tasks = m['tasks'] is Map
                        ? Map<String, dynamic>.from(m['tasks'] as Map)
                        : const <String, dynamic>{};
                    final active = (tasks['active'] as num?)?.toInt() ?? 0;
                    final inProg = (tasks['in_progress'] as num?)?.toInt() ?? 0;
                    final overdue = (tasks['overdue'] as num?)?.toInt() ?? 0;
                    final doneMonth =
                        (tasks['completed_this_month'] as num?)?.toInt() ?? 0;

                    return Card(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => AdminTeamMemberTasksScreen(
                              userId: id,
                              memberName: name,
                            ),
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  CircleAvatar(
                                    radius: 20,
                                    backgroundColor: AppColors.primaryDark,
                                    backgroundImage: avatar.isNotEmpty
                                        ? CachedNetworkImageProvider(
                                            Env.resolveUrl(avatar),
                                          )
                                        : null,
                                    child: avatar.isNotEmpty
                                        ? null
                                        : Text(
                                            name.isNotEmpty
                                                ? name[0].toUpperCase()
                                                : 'U',
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontWeight: FontWeight.w700,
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
                                          name,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 15,
                                          ),
                                        ),
                                        if (dept.isNotEmpty)
                                          Text(
                                            dept.toUpperCase(),
                                            style: const TextStyle(
                                              fontSize: 11,
                                              color: AppColors.textMuted,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  const Icon(
                                    Icons.chevron_right,
                                    color: AppColors.textMuted,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                children: [
                                  _MiniStatPill(
                                    label: 'Active',
                                    value: active,
                                    color: AppColors.primary,
                                  ),
                                  _MiniStatPill(
                                    label: 'In Progress',
                                    value: inProg,
                                    color: AppColors.warning,
                                  ),
                                  _MiniStatPill(
                                    label: 'Overdue',
                                    value: overdue,
                                    color: AppColors.danger,
                                  ),
                                  _MiniStatPill(
                                    label: 'Done/Mo',
                                    value: doneMonth,
                                    color: AppColors.success,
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
        ),
      ],
    );
  }
}

class _MiniStatPill extends StatelessWidget {
  const _MiniStatPill({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final int value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        '$label: $value',
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

class _TaskPoolCard extends ConsumerWidget {
  const _TaskPoolCard({
    required this.task,
    required this.onActionDone,
  });

  final Map<String, dynamic> task;
  final VoidCallback onActionDone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = (task['id'] as num?)?.toInt() ?? 0;
    final title = (task['title'] ?? 'Task').toString();
    final status = (task['status'] ?? 'open').toString();
    final priority = (task['priority'] ?? 'medium').toString();
    final due = (task['due_date'] ?? '').toString();
    final assignee = task['assignee'] is Map
        ? (task['assignee']['name'] ?? '').toString()
        : '';
    final canEscalate = task['can_escalate'] == true;
    final canRework = task['can_rework'] == true;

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
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                ),
                StatusBadge(status: priority),
                const SizedBox(width: 6),
                StatusBadge(status: status),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              [
                if (assignee.isNotEmpty) 'Assignee: $assignee',
                if (due.isNotEmpty) 'Due: $due',
              ].join(' • '),
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textMuted,
              ),
            ),
            if (canEscalate || canRework || status == 'in_review') ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  if (canEscalate)
                    OutlinedButton.icon(
                      onPressed: () => _promptAction(
                        context,
                        ref,
                        title: 'Escalate Task',
                        hint: 'Reason for escalation...',
                        onSubmit: (val) => ref
                            .read(adminRepositoryProvider)
                            .escalateTask(id, val),
                        successMsg: 'Task escalated to urgent.',
                      ),
                      icon: const Icon(Icons.priority_high, size: 16),
                      label: const Text('Escalate'),
                    ),
                  if (canRework)
                    OutlinedButton.icon(
                      onPressed: () => _promptAction(
                        context,
                        ref,
                        title: 'Request Rework',
                        hint: 'Rework notes...',
                        onSubmit: (val) => ref
                            .read(adminRepositoryProvider)
                            .reworkTask(id, val),
                        successMsg: 'Task sent for rework.',
                      ),
                      icon: const Icon(Icons.replay, size: 16),
                      label: const Text('Rework'),
                    ),
                  if (status == 'in_review')
                    FilledButton.icon(
                      onPressed: () async {
                        try {
                          await ref
                              .read(adminRepositoryProvider)
                              .reviewTask(id, 'approved');
                          onActionDone();
                          if (context.mounted) {
                            showAppSnackBar(context, 'Task approved.');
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
                      icon: const Icon(Icons.check, size: 16),
                      label: const Text('Approve'),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _promptAction(
    BuildContext context,
    WidgetRef ref, {
    required String title,
    required String hint,
    required Future<void> Function(String) onSubmit,
    required String successMsg,
  }) async {
    final ctrl = TextEditingController();
    final val = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: ctrl,
          maxLines: 2,
          decoration: InputDecoration(hintText: hint),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Submit'),
          ),
        ],
      ),
    );
    Future.delayed(const Duration(milliseconds: 300), ctrl.dispose);
    if (val == null || val.isEmpty) return;
    try {
      await onSubmit(val);
      onActionDone();
      if (context.mounted) showAppSnackBar(context, successMsg);
    } catch (e) {
      if (context.mounted) showAppSnackBar(context, e.toString(), isError: true);
    }
  }
}

class AdminTeamMemberTasksScreen extends ConsumerWidget {
  const AdminTeamMemberTasksScreen({
    super.key,
    required this.userId,
    required this.memberName,
  });

  final int userId;
  final String memberName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncData = ref.watch(_adminTeamMemberTasksProvider(userId));

    return Scaffold(
      appBar: AppBar(title: Text('$memberName — Tasks')),
      body: RefreshIndicator(
        onRefresh: () async =>
            ref.invalidate(_adminTeamMemberTasksProvider(userId)),
        child: asyncData.when(
          loading: () => const LoadingView(),
          error: (e, _) => ErrorStateView(
            error: e,
            onRetry: () =>
                ref.invalidate(_adminTeamMemberTasksProvider(userId)),
          ),
          data: (data) {
            final items = (data['items'] as List?)
                    ?.whereType<Map>()
                    .map((e) => Map<String, dynamic>.from(e))
                    .toList() ??
                const <Map<String, dynamic>>[];

            if (items.isEmpty) {
              return const EmptyStateView(
                icon: Icons.task_alt_outlined,
                title: 'No tasks assigned',
              );
            }

            return ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final t = items[index];
                return _TaskPoolCard(
                  task: t,
                  onActionDone: () =>
                      ref.invalidate(_adminTeamMemberTasksProvider(userId)),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

