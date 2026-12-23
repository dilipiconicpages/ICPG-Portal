import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../auth/presentation/auth_provider.dart';
import '../../auth/presentation/profile_screen.dart';
import '../../notifications/presentation/notifications_screen.dart';
import 'staff_dashboard_screen.dart';
import 'staff_projects_screen.dart';
import 'staff_tasks_screen.dart';

class StaffShellScreen extends ConsumerStatefulWidget {
  const StaffShellScreen({super.key});

  @override
  ConsumerState<StaffShellScreen> createState() => _StaffShellScreenState();
}

class _StaffShellScreenState extends ConsumerState<StaffShellScreen> {
  int _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;
    final hasSales = user != null &&
        (user.canAny(['leads.view', 'followups.view', 'sales_tracking.view']) ||
            user.isSales);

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
        title: 'HR & More',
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
      body: tabs[index].body,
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

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.fingerprint),
                title: const Text('Attendance & Shift Timer'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/staff/attendance'),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.event_available_outlined),
                title: const Text('Leaves & Approvals'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/staff/leaves'),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.receipt_long_outlined),
                title: const Text('My Expenses'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/staff/expenses'),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.confirmation_number_outlined),
                title: const Text('Internal Tickets'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/staff/tickets'),
              ),
              if (user != null &&
                  (user.can('team.view') || user.isManager || user.isHr)) ...[
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.groups_outlined),
                  title: const Text('Team Roster'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/staff/team'),
                ),
              ],
              if (user != null &&
                  (user.can('whatsapp.view') || user.isSales)) ...[
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.chat_outlined),
                  title: const Text('WhatsApp Inbox'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/staff/whatsapp'),
                ),
              ],
            ],
          ),
        ),
        if (user != null && (user.isManager || user.isAdmin)) ...[
          const SizedBox(height: 20),
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: Text(
              'ADMINISTRATION',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    letterSpacing: 1.1,
                    fontWeight: FontWeight.w700,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
          ),
          Card(
            child: Column(
              children: [
                ExpansionTile(
                  leading: const Icon(Icons.calendar_today_outlined),
                  title: const Text('Attendance'),
                  shape: const Border(),
                  collapsedShape: const Border(),
                  children: [
                    ListTile(
                      contentPadding: const EdgeInsets.only(left: 56, right: 16),
                      title: const Text('Daily Sheet'),
                      trailing: const Icon(Icons.chevron_right, size: 18),
                      onTap: () => context.push('/admin/attendance/daily'),
                    ),
                    ListTile(
                      contentPadding: const EdgeInsets.only(left: 56, right: 16),
                      title: const Text('Monthly Summary'),
                      trailing: const Icon(Icons.chevron_right, size: 18),
                      onTap: () => context.push('/admin/attendance/monthly'),
                    ),
                  ],
                ),
                const Divider(height: 1),
                ExpansionTile(
                  leading: const Icon(Icons.access_time_outlined),
                  title: const Text('Leave Management'),
                  shape: const Border(),
                  collapsedShape: const Border(),
                  children: [
                    ListTile(
                      contentPadding: const EdgeInsets.only(left: 56, right: 16),
                      title: const Text('Leave Requests'),
                      trailing: const Icon(Icons.chevron_right, size: 18),
                      onTap: () => context.push('/staff/leaves/approvals'),
                    ),
                    ListTile(
                      contentPadding: const EdgeInsets.only(left: 56, right: 16),
                      title: const Text('Leave Balances'),
                      trailing: const Icon(Icons.chevron_right, size: 18),
                      onTap: () => context.push('/admin/leaves/balances'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
