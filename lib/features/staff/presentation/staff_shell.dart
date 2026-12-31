import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/env.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../admin/data/admin_repository.dart';

import '../../auth/presentation/auth_provider.dart';
import '../../auth/presentation/profile_screen.dart';
import '../../notifications/presentation/notifications_screen.dart';
import '../../staff/domain/staff_models.dart';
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
              (user.isManager ||
                  user.isAdmin ||
                  user.can('projects.create') ||
                  user.can('projects.manage') ||
                  user.can('team.view') ||
                  user.can('leaves.approve') ||
                  user.role.toLowerCase() == 'manager' ||
                  (user.designation ?? '').toLowerCase().contains('manager') ||
                  (user.designation ?? '').toLowerCase().contains('lead') ||
                  (user.designation ?? '').toLowerCase().contains('head')))
          ? FloatingActionButton.extended(
              onPressed: () => showNewProjectSheet(context, ref),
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
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => StaffCreateTaskScreen(
          initialProjectId: initialProjectId,
          initialProjectName: initialProjectName,
        ),
      ),
    );
    if (created == true && context.mounted) {
      showAppSnackBar(context, 'Task created.');
    }
  }

  Future<void> showNewProjectSheet(BuildContext context, WidgetRef ref) async {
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
                      child: AppPickerField<String>(
                        value: accentColor,
                        labelText: 'Accent color',
                        options: const [
                          AppPickerOption(value: 'indigo', label: 'indigo'),
                          AppPickerOption(value: 'emerald', label: 'emerald'),
                          AppPickerOption(value: 'amber', label: 'amber'),
                          AppPickerOption(value: 'rose', label: 'rose'),
                          AppPickerOption(value: 'sky', label: 'sky'),
                        ],
                        onSelected: (v) =>
                            setSheetState(() => accentColor = v),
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

class StaffCreateTaskScreen extends ConsumerStatefulWidget {
  const StaffCreateTaskScreen({
    super.key,
    this.initialProjectId,
    this.initialProjectName,
    this.isAdmin = false,
  });

  final int? initialProjectId;
  final String? initialProjectName;
  final bool isAdmin;

  @override
  ConsumerState<StaffCreateTaskScreen> createState() =>
      _StaffCreateTaskScreenState();
}

class _StaffCreateTaskScreenState extends ConsumerState<StaffCreateTaskScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _outcomesCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  String _priority = 'medium';
  int? _projectId;
  String _projectName = 'No project';
  int? _assigneeId;
  String _assigneeName = 'Me (default)';
  DateTime? _startDate;
  DateTime? _dueDate;
  bool _requiresReview = false;
  bool _saving = false;
  String? _error;
  List<ProjectModel>? _adminProjects;

  @override
  void initState() {
    super.initState();
    _projectId = widget.initialProjectId;
    if (widget.initialProjectName != null &&
        widget.initialProjectName!.isNotEmpty) {
      _projectName = widget.initialProjectName!;
    }
    if (widget.isAdmin) {
      ref.read(adminRepositoryProvider).getProjects().then((list) {
        if (mounted) setState(() => _adminProjects = list);
      }).catchError((_) {});
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _outcomesCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  String _fmtDate(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  InputDecoration _dec(String label, String hint) => InputDecoration(
        labelText: label,
        hintText: hint,
        hintStyle: TextStyle(color: AppColors.textMuted.withValues(alpha: 0.55)),
        floatingLabelBehavior: FloatingLabelBehavior.always,
      );

  Future<void> _pickProject() async {
    final searchCtrl = TextEditingController();
    final picked = await showModalBottomSheet<int?>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (pCtx) => Consumer(
        builder: (pCtx, modalRef, _) => StatefulBuilder(
          builder: (pCtx, setPickState) {
            final List<ProjectModel> projects = widget.isAdmin
                ? (_adminProjects ?? const <ProjectModel>[])
                : modalRef.watch(staffProjectsProvider).maybeWhen(
                      data: (p) => p,
                      orElse: () => const <ProjectModel>[],
                    );
            final q = searchCtrl.text.trim().toLowerCase();
            final filtered = q.isEmpty
                ? projects
                : projects
                    .where((p) => p.name.toLowerCase().contains(q))
                    .toList();
            return SizedBox(
              height: MediaQuery.of(pCtx).size.height * 0.55,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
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
                          trailing: _projectId == null
                              ? const Icon(
                                  Icons.check,
                                  color: AppColors.primary,
                                )
                              : null,
                          onTap: () => Navigator.pop(pCtx, -1),
                        ),
                        ...filtered.map(
                          (p) => ListTile(
                            leading: const Icon(
                              Icons.folder_outlined,
                              size: 20,
                              color: AppColors.primary,
                            ),
                            title: Text(p.name),
                            trailing: _projectId == p.id
                                ? const Icon(
                                    Icons.check,
                                    color: AppColors.primary,
                                  )
                                : null,
                            onTap: () => Navigator.pop(pCtx, p.id),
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
    if (picked != null && mounted) {
      final List<ProjectModel> projects = widget.isAdmin
          ? (_adminProjects ?? const <ProjectModel>[])
          : ref.read(staffProjectsProvider).maybeWhen(
                data: (p) => p,
                orElse: () => const <ProjectModel>[],
              );
      setState(() {
        if (picked == -1) {
          _projectId = null;
          _projectName = 'No project';
        } else {
          _projectId = picked;
          _projectName = projects.firstWhere((p) => p.id == picked).name;
        }
      });
    }
  }

  Future<void> _pickAssignee() async {
    final searchCtrl = TextEditingController();
    final picked = await showModalBottomSheet<int?>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (mCtx) => Consumer(
        builder: (mCtx, modalRef, _) => StatefulBuilder(
          builder: (mCtx, setPickState) {
            final asyncMembers = modalRef.watch(staffTaskDelegatesProvider);
            final List<TeamMemberModel> members = asyncMembers.maybeWhen(
              data: (m) => m,
              orElse: () => const <TeamMemberModel>[],
            );
            final q = searchCtrl.text.trim().toLowerCase();
            final filtered = q.isEmpty
                ? members
                : members
                    .where(
                      (m) =>
                          m.name.toLowerCase().contains(q) ||
                          (m.designation ?? '').toLowerCase().contains(q) ||
                          (m.department ?? '').toLowerCase().contains(q),
                    )
                    .toList();
            return SizedBox(
              height: MediaQuery.of(mCtx).size.height * 0.55,
              child: Column(
                children: [
                  if (asyncMembers.isLoading)
                    const LinearProgressIndicator(minHeight: 2),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                    child: TextField(
                      controller: searchCtrl,
                      onChanged: (_) => setPickState(() {}),
                      decoration: const InputDecoration(
                        hintText: 'Search team member...',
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
                            child: Icon(Icons.person_outline, size: 16),
                          ),
                          title: const Text('Me (default)'),
                          trailing: _assigneeId == null
                              ? const Icon(
                                  Icons.check,
                                  color: AppColors.primary,
                                )
                              : null,
                          onTap: () => Navigator.pop(mCtx, -1),
                        ),
                        ...filtered.map((m) {
                          final initials = m.name
                              .trim()
                              .split(' ')
                              .where((w) => w.isNotEmpty)
                              .take(2)
                              .map((w) => w[0].toUpperCase())
                              .join();
                          final dept = (m.department ?? '').trim();
                          final titleDept = dept.isEmpty
                              ? ''
                              : dept[0].toUpperCase() + dept.substring(1);
                          return ListTile(
                            leading: CircleAvatar(
                              radius: 16,
                              backgroundImage:
                                  (m.avatar != null && m.avatar!.isNotEmpty)
                                      ? CachedNetworkImageProvider(
                                          Env.resolveUrl(m.avatar!),
                                        )
                                      : null,
                              child: (m.avatar != null && m.avatar!.isNotEmpty)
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
                            subtitle: titleDept.isEmpty
                                ? null
                                : Text(
                                    titleDept,
                                    style: const TextStyle(fontSize: 11),
                                  ),
                            trailing: _assigneeId == m.id
                                ? const Icon(
                                    Icons.check,
                                    color: AppColors.primary,
                                  )
                                : null,
                            onTap: () => Navigator.pop(mCtx, m.id),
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
      final List<TeamMemberModel> members =
          ref.read(staffTaskDelegatesProvider).maybeWhen(
                data: (m) => m,
                orElse: () => const <TeamMemberModel>[],
              );
      setState(() {
        if (picked == -1) {
          _assigneeId = null;
          _assigneeName = 'Me (default)';
        } else {
          _assigneeId = picked;
          _assigneeName = members.firstWhere((m) => m.id == picked).name;
        }
      });
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(adminRepositoryProvider).createTask(
            title: _titleCtrl.text.trim(),
            projectId: _projectId,
            assigneeId: _assigneeId,
            priority: _priority,
            description: _descCtrl.text.trim().isNotEmpty
                ? _descCtrl.text.trim()
                : null,
            dueDate: _dueDate != null ? _fmtDate(_dueDate!) : null,
          );
      ref.invalidate(staffTasksProvider((status: null, view: 'my_tasks')));
      ref.invalidate(staffTasksStatsProvider);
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
      appBar: AppBar(title: const Text('Create New Task')),
      bottomNavigationBar: StickyFormBottomBar(
        submitLabel: 'Create task',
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
                      controller: _titleCtrl,
                      decoration: _dec(
                        'Title *',
                        'e.g. Prepare Q3 campaign deck',
                      ),
                      validator: (v) =>
                          (v == null || v.trim().isEmpty) ? 'Required' : null,
                    ),
                    const SizedBox(height: 12),
                    AppPickerField<String>(
                      value: _priority,
                      labelText: 'Priority',
                      options: const [
                        AppPickerOption(value: 'low', label: 'Low'),
                        AppPickerOption(value: 'medium', label: 'Medium'),
                        AppPickerOption(value: 'high', label: 'High'),
                        AppPickerOption(value: 'urgent', label: 'Urgent'),
                      ],
                      onSelected: (v) => setState(() => _priority = v),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _descCtrl,
                      maxLines: 3,
                      decoration: _dec(
                        'Description',
                        'Background and instructions...',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _outcomesCtrl,
                      maxLines: 2,
                      decoration: _dec(
                        'Expected outcomes',
                        'What must be true for this task to be done?',
                      ),
                    ),
                    const SizedBox(height: 12),
                    InkWell(
                      onTap: _pickProject,
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'Project',
                          suffixIcon: Icon(Icons.keyboard_arrow_down),
                        ),
                        child: Text(_projectName),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            onTap: () async {
                              final picked = await showDatePicker(
                                context: context,
                                initialDate: _startDate ?? DateTime.now(),
                                firstDate: DateTime(2020),
                                lastDate: DateTime(2035),
                              );
                              if (picked != null) {
                                setState(() => _startDate = picked);
                              }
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
                        const SizedBox(width: 10),
                        Expanded(
                          child: InkWell(
                            onTap: () async {
                              final picked = await showDatePicker(
                                context: context,
                                initialDate: _dueDate ?? DateTime.now(),
                                firstDate: DateTime(2020),
                                lastDate: DateTime(2035),
                              );
                              if (picked != null) {
                                setState(() => _dueDate = picked);
                              }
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
                    InkWell(
                      onTap: _pickAssignee,
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'Assign to',
                          suffixIcon: Icon(Icons.keyboard_arrow_down),
                        ),
                        child: Text(_assigneeName),
                      ),
                    ),
                    const SizedBox(height: 6),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      value: _requiresReview,
                      onChanged: (v) =>
                          setState(() => _requiresReview = v ?? false),
                      title: const Text(
                        'Requires review before completion',
                        style: TextStyle(fontSize: 13),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _notesCtrl,
                      decoration: _dec(
                        'Assignment notes',
                        'Context for the assignee',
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
