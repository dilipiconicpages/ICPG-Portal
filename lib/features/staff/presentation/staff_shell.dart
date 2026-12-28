import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/env.dart';

import '../../../core/widgets/common_widgets.dart';
import '../../admin/data/admin_repository.dart';

import '../../auth/presentation/auth_provider.dart';
import '../../auth/presentation/profile_screen.dart';
import '../../notifications/presentation/notifications_screen.dart';
import 'staff_dashboard_screen.dart';
import 'staff_projects_screen.dart';
import 'staff_tasks_screen.dart';
import 'staff_team_screen.dart';

class StaffShellScreen extends ConsumerStatefulWidget {
  const StaffShellScreen({super.key});

  static Future<void> showNewTaskSheetGlobal(
    BuildContext context,
    WidgetRef ref, {
    int? initialProjectId,
    String? initialProjectName,
  }) =>
      _StaffShellScreenState.showNewTaskSheetStatic(
        context,
        ref,
        initialProjectId: initialProjectId,
        initialProjectName: initialProjectName,
      );

  @override
  ConsumerState<StaffShellScreen> createState() => _StaffShellScreenState();
}

class _StaffShellScreenState extends ConsumerState<StaffShellScreen> {
  int _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;
    final hasSales = user != null && user.canAccessSales;

    final tabs = <({
      String title,
      IconData icon,
      IconData activeIcon,
      Widget body,
    })>[
      (
        title: 'Home',
        icon: Icons.home_outlined,
        activeIcon: Icons.home,
        body: const StaffDashboardScreen(),
      ),
      (
        title: 'Projects',
        icon: Icons.folder_outlined,
        activeIcon: Icons.folder,
        body: const StaffProjectsListView(),
      ),
      (
        title: 'Tasks',
        icon: Icons.task_alt_outlined,
        activeIcon: Icons.task_alt,
        body: const StaffTasksListView(),
      ),
      if (hasSales)
        (
          title: 'Sales',
          icon: Icons.trending_up_outlined,
          activeIcon: Icons.trending_up,
          body: const _StaffSalesTabEmbed(),
        ),
      (
        title: 'More',
        icon: Icons.grid_view_outlined,
        activeIcon: Icons.grid_view,
        body: const _StaffMoreMenu(),
      ),
    ];

    final index = _selectedIndex.clamp(0, tabs.length - 1);

    return Scaffold(
      appBar: AppBar(
        title: Text(tabs[index].title),
        actions: const [
          NotificationBellButton(),
          ProfileAvatarButton(),
        ],
      ),
      floatingActionButton: (tabs[index].title == 'Projects' &&
              user != null &&
              (user.isManager || user.isAdmin))
          ? FloatingActionButton.extended(
              onPressed: () => _showNewProjectSheet(context, ref),
              icon: const Icon(Icons.add),
              label: const Text('New Project'),
            )
          : tabs[index].title == 'Tasks'
              ? FloatingActionButton.extended(
                  onPressed: () => showNewTaskSheet(context, ref),
                  icon: const Icon(Icons.add),
                  label: const Text('New Task'),
                )
              : null,
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 200),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, animation) {
          return FadeTransition(
            opacity: animation,
            child: child,
          );
        },
        child: KeyedSubtree(
          key: ValueKey(tabs[index].title),
          child: tabs[index].body,
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: (v) => setState(() => _selectedIndex = v),
        destinations: tabs
            .map(
              (t) => NavigationDestination(
                icon: Icon(t.icon),
                selectedIcon: Icon(t.activeIcon),
                label: t.title,
              ),
            )
            .toList(),
      ),
    );
  }
  static Future<void> showNewTaskSheetStatic(
    BuildContext context,
    WidgetRef ref, {
    int? initialProjectId,
    String? initialProjectName,
  }) =>
      _showNewTaskSheetImpl(
        context,
        ref,
        initialProjectId: initialProjectId,
        initialProjectName: initialProjectName,
      );

  Future<void> showNewTaskSheet(
    BuildContext context,
    WidgetRef ref, {
    int? initialProjectId,
    String? initialProjectName,
  }) =>
      _showNewTaskSheetImpl(
        context,
        ref,
        initialProjectId: initialProjectId,
        initialProjectName: initialProjectName,
      );

  static Future<void> _showNewTaskSheetImpl(
    BuildContext context,
    WidgetRef ref, {
    int? initialProjectId,
    String? initialProjectName,
  }) async {
    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final outcomesCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    String priority = 'medium';
    int? projectId = initialProjectId;
    String projectName = initialProjectName ?? 'No project';
    int? assigneeId;
    String assigneeName = 'Me (default)';
    DateTime? startDate;
    DateTime? dueDate;
    bool requiresReview = false;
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
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Create New Task',
                      style: Theme.of(ctx)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(ctx),
                      icon: const Icon(Icons.close, size: 18),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Title *',
                    hintText: 'e.g. Prepare Q3 campaign deck',
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: priority,
                  decoration: const InputDecoration(labelText: 'Priority'),
                  items: const ['low', 'medium', 'high', 'urgent']
                      .map(
                        (p) => DropdownMenuItem(
                          value: p,
                          child: Text(p[0].toUpperCase() + p.substring(1)),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setSheetState(() => priority = v);
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: descCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Description',
                    hintText: 'Background and instructions...',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: outcomesCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Expected outcomes',
                    hintText: 'What must be true for this task to be done?',
                  ),
                ),
                const SizedBox(height: 12),
                InkWell(
                  onTap: () async {
                    final searchCtrl = TextEditingController();
                    final picked = await showModalBottomSheet<int?>(
                      context: ctx,
                      isScrollControlled: true,
                      shape: const RoundedRectangleBorder(
                        borderRadius:
                            BorderRadius.vertical(top: Radius.circular(20)),
                      ),
                      builder: (pCtx) => Consumer(
                        builder: (pCtx, modalRef, _) => StatefulBuilder(
                          builder: (pCtx, setPickState) {
                            final projects = modalRef
                                .watch(staffProjectsProvider)
                                .maybeWhen(
                                  data: (p) => p,
                                  orElse: () => const [],
                                );
                            final q = searchCtrl.text.trim().toLowerCase();
                          final filtered = q.isEmpty
                              ? projects
                              : projects
                                  .where(
                                    (p) => p.name.toLowerCase().contains(q),
                                  )
                                  .toList();
                          return SizedBox(
                            height: MediaQuery.of(pCtx).size.height * 0.55,
                            child: Column(
                              children: [
                                Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: TextField(
                                    controller: searchCtrl,
                                    onChanged: (_) => setPickState(() {}),
                                    decoration: const InputDecoration(
                                      hintText: 'Search projects...',
                                      prefixIcon: Icon(Icons.search, size: 18),
                                      isDense: true,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: ListView(
                                    children: [
                                      ListTile(
                                        leading: const Icon(
                                          Icons.layers_clear_outlined,
                                          size: 20,
                                        ),
                                        title: const Text('No project'),
                                        trailing: projectId == null
                                            ? const Icon(
                                                Icons.check,
                                                color: Color(0xFF4F46E5),
                                              )
                                            : null,
                                        onTap: () => Navigator.pop(pCtx, -1),
                                      ),
                                      ...filtered.map(
                                        (p) => ListTile(
                                          leading: const Icon(
                                            Icons.folder_outlined,
                                            size: 20,
                                            color: Color(0xFF4F46E5),
                                          ),
                                          title: Text(p.name),
                                          trailing: projectId == p.id
                                              ? const Icon(
                                                  Icons.check,
                                                  color: Color(0xFF4F46E5),
                                                )
                                              : null,
                                          onTap: () =>
                                              Navigator.pop(pCtx, p.id),
                                        ),
                                      ),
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
                    if (picked != null) {
                      final projects = ref
                          .read(staffProjectsProvider)
                          .maybeWhen(data: (p) => p, orElse: () => []);
                      setSheetState(() {
                        if (picked == -1) {
                          projectId = null;
                          projectName = 'No project';
                        } else {
                          projectId = picked;
                          projectName = projects
                              .firstWhere((p) => p.id == picked)
                              .name;
                        }
                      });
                    }
                  },
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Project',
                      suffixIcon: Icon(Icons.keyboard_arrow_down),
                    ),
                    child: Text(projectName),
                  ),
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
                            startDate != null
                                ? fmtDate(startDate!)
                                : 'mm/dd/yyyy',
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
                            dueDate != null ? fmtDate(dueDate!) : 'mm/dd/yyyy',
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                InkWell(
                  onTap: () async {
                    final searchCtrl = TextEditingController();
                    final picked = await showModalBottomSheet<int?>(
                      context: ctx,
                      isScrollControlled: true,
                      shape: const RoundedRectangleBorder(
                        borderRadius:
                            BorderRadius.vertical(top: Radius.circular(20)),
                      ),
                      builder: (mCtx) => Consumer(
                        builder: (mCtx, modalRef, _) => StatefulBuilder(
                          builder: (mCtx, setPickState) {
                            final members = modalRef
                                .watch(staffTeamProvider)
                                .maybeWhen(
                                  data: (m) => m,
                                  orElse: () => const [],
                                );
                            final q = searchCtrl.text.trim().toLowerCase();
                            final filtered = q.isEmpty
                                ? members
                                : members
                                    .where(
                                      (m) =>
                                          m.name.toLowerCase().contains(q) ||
                                          (m.designation ?? '')
                                              .toLowerCase()
                                              .contains(q),
                                    )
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
                                        hintText: 'Search team member...',
                                        prefixIcon:
                                            Icon(Icons.search, size: 18),
                                        isDense: true,
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    child: ListView(
                                      children: [
                                        ListTile(
                                          leading: const CircleAvatar(
                                            radius: 16,
                                            child: Icon(Icons.person_outline,
                                                size: 16),
                                          ),
                                          title: const Text('Me (default)'),
                                          trailing: assigneeId == null
                                              ? const Icon(
                                                  Icons.check,
                                                  color: Color(0xFF4F46E5),
                                                )
                                              : null,
                                          onTap: () => Navigator.pop(mCtx, -1),
                                        ),
                                        ...filtered.map((m) {
                                          final String initials = m.name
                                              .toString()
                                              .trim()
                                              .split(' ')
                                              .where((String w) => w.isNotEmpty)
                                              .take(2)
                                              .map(
                                                (String w) =>
                                                    w[0].toUpperCase(),
                                              )
                                              .join();
                                          final String dept =
                                              (m.department ?? '').toString().trim();
                                          final String titleDept = dept.isEmpty
                                              ? ''
                                              : dept[0].toUpperCase() +
                                                  dept.substring(1);
                                          return ListTile(
                                            leading: CircleAvatar(
                                              radius: 16,
                                              backgroundImage:
                                                  (m.avatar != null &&
                                                          m.avatar
                                                              .toString()
                                                              .isNotEmpty)
                                                      ? CachedNetworkImageProvider(
                                                          Env.resolveUrl(
                                                            m.avatar.toString(),
                                                          ),
                                                        )
                                                      : null,
                                              child: (m.avatar != null &&
                                                      m.avatar
                                                          .toString()
                                                          .isNotEmpty)
                                                  ? null
                                                  : Text(
                                                      initials.isEmpty
                                                          ? 'U'
                                                          : initials,
                                                      style: const TextStyle(
                                                        fontSize: 11,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                      ),
                                                    ),
                                            ),
                                            title: Text(m.name),
                                            subtitle: titleDept.isNotEmpty
                                                ? Text(titleDept)
                                                : null,
                                            trailing: assigneeId == m.id
                                                ? const Text(
                                                    'Selected',
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      color: Color(0xFF4F46E5),
                                                    ),
                                                  )
                                                : null,
                                            onTap: () =>
                                                Navigator.pop(mCtx, m.id),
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
                    if (picked != null) {
                      final members = ref
                          .read(staffTeamProvider)
                          .maybeWhen(data: (m) => m, orElse: () => []);
                      setSheetState(() {
                        if (picked == -1) {
                          assigneeId = null;
                          assigneeName = 'Me (default)';
                        } else {
                          assigneeId = picked;
                          assigneeName = members
                              .firstWhere((m) => m.id == picked)
                              .name;
                        }
                      });
                    }
                  },
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Assign to',
                      suffixIcon: Icon(Icons.keyboard_arrow_down),
                    ),
                    child: Text(assigneeName),
                  ),
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: requiresReview,
                  onChanged: (v) =>
                      setSheetState(() => requiresReview = v ?? false),
                  title: const Text(
                    'Requires review before completion',
                    style: TextStyle(fontSize: 13),
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Assignment notes',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: notesCtrl,
                  decoration: const InputDecoration(
                    hintText: 'Context for the assignee',
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed:
                            saving ? null : () => Navigator.pop(ctx),
                        child: const Text('Cancel'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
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
                                        projectId: projectId,
                                        assigneeId: assigneeId,
                                        priority: priority,
                                        description: descCtrl.text
                                                .trim()
                                                .isNotEmpty
                                            ? descCtrl.text.trim()
                                            : null,
                                        dueDate: dueDate != null
                                            ? fmtDate(dueDate!)
                                            : null,
                                      );
                                  ref.invalidate(
                                    staffTasksProvider(
                                      (status: null, view: 'my_tasks'),
                                    ),
                                  );
                                  ref.invalidate(staffTasksStatsProvider);
                                  if (ctx.mounted) Navigator.pop(ctx);
                                  if (context.mounted) {
                                    showAppSnackBar(context, 'Task created.');
                                  }
                                } catch (e) {
                                  setSheetState(() => saving = false);
                                  if (context.mounted) {
                                    showAppSnackBar(
                                      context,
                                      e.toString(),
                                      isError: true,
                                    );
                                  }
                                }
                              },
                        child: Text(saving ? 'Creating...' : 'Create task'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showNewProjectSheet(BuildContext context, WidgetRef ref) async {
    final nameCtrl = TextEditingController();
    final clientCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    String accentColor = 'indigo';
    String? projectLead;
    DateTime? startDate;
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
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'New Project',
                      style: Theme.of(ctx)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(ctx),
                      icon: const Icon(Icons.close, size: 18),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Project title *',
                    hintText: 'e.g. Apex Diagnostics — SEO & Website',
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: clientCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Client / POC',
                          hintText: 'Optional client name',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: accentColor,
                        decoration:
                            const InputDecoration(labelText: 'Accent color'),
                        items: const ['indigo', 'emerald', 'amber', 'rose', 'sky']
                            .map(
                              (c) => DropdownMenuItem(value: c, child: Text(c)),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setSheetState(() => accentColor = v);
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
                            startDate != null
                                ? fmtDate(startDate!)
                                : 'mm/dd/yyyy',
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
                            dueDate != null ? fmtDate(dueDate!) : 'mm/dd/yyyy',
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                InkWell(
                  onTap: () async {
                    final searchCtrl = TextEditingController();
                    final picked = await showModalBottomSheet<String?>(
                      context: ctx,
                      isScrollControlled: true,
                      shape: const RoundedRectangleBorder(
                        borderRadius:
                            BorderRadius.vertical(top: Radius.circular(20)),
                      ),
                      builder: (pickCtx) => Consumer(
                        builder: (pickCtx, modalRef, _) => StatefulBuilder(
                          builder: (pickCtx, setPickState) {
                            final isAdmin =
                                modalRef.read(authProvider).user?.isAdmin ==
                                    true;
                            final allMembers = isAdmin
                                ? modalRef.watch(adminLookupsProvider).maybeWhen(
                                      data: (lk) => lk.staff
                                          .map((s) => (name: s.name, role: ''))
                                          .toList(),
                                      orElse: () =>
                                          <({String name, String role})>[],
                                    )
                                : modalRef.watch(staffTeamProvider).maybeWhen(
                                      data: (members) => members
                                          .map(
                                            (m) => (
                                              name: m.name,
                                              role: m.designation ?? '',
                                            ),
                                          )
                                          .toList(),
                                      orElse: () =>
                                          <({String name, String role})>[],
                                    );
                          final q = searchCtrl.text.trim().toLowerCase();
                          final filtered = q.isEmpty
                              ? allMembers
                              : allMembers
                                  .where(
                                    (m) =>
                                        m.name.toLowerCase().contains(q) ||
                                        m.role.toLowerCase().contains(q),
                                  )
                                  .toList();
                          return SizedBox(
                            height: MediaQuery.of(pickCtx).size.height * 0.6,
                            child: Column(
                              children: [
                                Padding(
                                  padding: const EdgeInsets.all(16),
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
                                Expanded(
                                  child: ListView(
                                    children: [
                                      ListTile(
                                        leading: const CircleAvatar(
                                          radius: 16,
                                          child: Icon(Icons.person_off_outlined,
                                              size: 16),
                                        ),
                                        title: const Text('Unassigned'),
                                        onTap: () =>
                                            Navigator.pop(pickCtx, '__NONE__'),
                                      ),
                                      ...filtered.map((m) {
                                        final initials = m.name
                                            .trim()
                                            .split(' ')
                                            .where((w) => w.isNotEmpty)
                                            .take(2)
                                            .map((w) => w[0].toUpperCase())
                                            .join();
                                        final avatarUrl = modalRef
                                            .watch(staffTeamProvider)
                                            .maybeWhen(
                                              data: (members) {
                                                for (final tm in members) {
                                                  if (tm.name == m.name) {
                                                    return tm.avatar;
                                                  }
                                                }
                                                return null;
                                              },
                                              orElse: () => null,
                                            );
                                        return ListTile(
                                          leading: CircleAvatar(
                                            radius: 16,
                                            backgroundImage: (avatarUrl !=
                                                        null &&
                                                    avatarUrl.isNotEmpty)
                                                ? CachedNetworkImageProvider(
                                                    Env.resolveUrl(avatarUrl),
                                                  )
                                                : null,
                                            child: (avatarUrl != null &&
                                                    avatarUrl.isNotEmpty)
                                                ? null
                                                : Text(
                                                    initials.isEmpty
                                                        ? 'U'
                                                        : initials,
                                                    style: const TextStyle(
                                                      fontSize: 11,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                    ),
                                                  ),
                                          ),
                                          title: Text(m.name),
                                          subtitle: m.role.isNotEmpty
                                              ? Text(
                                                  m.role
                                                      .trim()
                                                      .split(' ')
                                                      .where((w) => w.isNotEmpty)
                                                      .map(
                                                        (w) =>
                                                            w[0].toUpperCase() +
                                                            w.substring(1),
                                                      )
                                                      .join(' '),
                                                )
                                              : null,
                                          trailing: projectLead == m.name
                                              ? const Text(
                                                  'Selected',
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w600,
                                                    color: Color(0xFF4F46E5),
                                                  ),
                                                )
                                              : null,
                                          onTap: () =>
                                              Navigator.pop(pickCtx, m.name),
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
                    if (picked != null) {
                      setSheetState(
                        () => projectLead = picked == '__NONE__' ? null : picked,
                      );
                    }
                  },
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Project Lead',
                      suffixIcon: Icon(Icons.keyboard_arrow_down),
                    ),
                    child: Text(projectLead ?? 'Unassigned'),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: descCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: "What we're delivering (Description)",
                    hintText: 'Scope, key deliverables, or client notes...',
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed:
                            saving ? null : () => Navigator.pop(ctx),
                        child: const Text('Cancel'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        onPressed: saving
                            ? null
                            : () async {
                                final name = nameCtrl.text.trim();
                                if (name.isEmpty) return;
                                setSheetState(() => saving = true);
                                try {
                                  await ref
                                      .read(adminRepositoryProvider)
                                      .createProject(
                                        name: name,
                                        description: descCtrl.text
                                                .trim()
                                                .isNotEmpty
                                            ? descCtrl.text.trim()
                                            : null,
                                        deadline: dueDate != null
                                            ? fmtDate(dueDate!)
                                            : null,
                                      );
                                  ref.invalidate(staffProjectsProvider);
                                  if (ctx.mounted) Navigator.pop(ctx);
                                  if (context.mounted) {
                                    showAppSnackBar(
                                      context,
                                      'Project created.',
                                    );
                                  }
                                } catch (e) {
                                  setSheetState(() => saving = false);
                                  if (context.mounted) {
                                    showAppSnackBar(
                                      context,
                                      e.toString(),
                                      isError: true,
                                    );
                                  }
                                }
                              },
                        child:
                            Text(saving ? 'Creating...' : 'Create project'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StaffSalesTabEmbed extends StatelessWidget {
  const _StaffSalesTabEmbed();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: ListTile(
            leading: const Icon(Icons.leaderboard_outlined),
            title: const Text('Leads, Follow-Ups & Tracking'),
            subtitle: const Text('Open full Sales workspace'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/staff/sales'),
          ),
        ),
        const SizedBox(height: 10),
        Card(
          child: ListTile(
            leading: const Icon(Icons.chat_outlined),
            title: const Text('WhatsApp Inbox'),
            subtitle: const Text('Reply to leads and send media'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/staff/whatsapp'),
          ),
        ),
      ],
    );
  }
}

class _StaffMoreMenu extends ConsumerWidget {
  const _StaffMoreMenu();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).user;

    final tiles = <({IconData icon, Color color, String label, String route})>[
      (
        icon: Icons.event_available_outlined,
        color: const Color(0xFF1D4ED8),
        label: 'Attendance',
        route: '/staff/attendance',
      ),
      (
        icon: Icons.schedule_outlined,
        color: const Color(0xFF16A34A),
        label: 'Leaves',
        route: '/staff/leaves',
      ),
      (
        icon: Icons.receipt_long_outlined,
        color: const Color(0xFFD97706),
        label: 'Expenses',
        route: '/staff/expenses',
      ),
      (
        icon: Icons.confirmation_number_outlined,
        color: const Color(0xFFDC2626),
        label: 'Tickets',
        route: '/staff/tickets',
      ),
      if (user != null &&
          (user.can('team.view') || user.isManager || user.isHr))
        (
          icon: Icons.groups_outlined,
          color: const Color(0xFF4F46E5),
          label: 'Team',
          route: '/staff/team',
        ),
      if (user != null && user.canAccessMarketing) ...[
        (
          icon: Icons.calendar_month_outlined,
          color: const Color(0xFF0284C7),
          label: 'Content',
          route: '/staff/content',
        ),
        (
          icon: Icons.chat_outlined,
          color: const Color(0xFF16A34A),
          label: 'WhatsApp',
          route: '/staff/whatsapp',
        ),
        (
          icon: Icons.campaign_outlined,
          color: const Color(0xFF7C3AED),
          label: 'Marketing',
          route: '/staff/marketing',
        ),
      ],
    ];

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 12),
          child: Text(
            'Workspace & People',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
          ),
        ),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: 1.05,
          ),
          itemCount: tiles.length,
          itemBuilder: (context, idx) {
            final item = tiles[idx];
            return Card(
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => context.push(item.route),
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(item.icon, size: 26, color: item.color),
                      const SizedBox(height: 8),
                      Text(
                        item.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.labelMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
        if (user != null && (user.isManager || user.isAdmin)) ...[
          const SizedBox(height: 24),
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 12),
            child: Text(
              'Administration',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
          ),
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 3,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: 1.05,
            children: [
              for (final item in const [
                (
                  icon: Icons.today_outlined,
                  color: Color(0xFF1D4ED8),
                  label: 'Daily Attendance',
                  route: '/admin/attendance/daily',
                ),
                (
                  icon: Icons.calendar_month_outlined,
                  color: Color(0xFF0284C7),
                  label: 'Monthly Attendance',
                  route: '/admin/attendance/monthly',
                ),
                (
                  icon: Icons.pending_actions_outlined,
                  color: Color(0xFFD97706),
                  label: 'Leave Requests',
                  route: '/staff/leaves/approvals',
                ),
                (
                  icon: Icons.account_balance_wallet_outlined,
                  color: Color(0xFF16A34A),
                  label: 'Leave Balances',
                  route: '/admin/leaves/balances',
                ),
              ])
                Card(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => context.push(item.route),
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(item.icon, size: 26, color: item.color),
                          const SizedBox(height: 8),
                          Text(
                            item.label,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}
