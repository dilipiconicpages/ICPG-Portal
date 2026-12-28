import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../auth/presentation/auth_provider.dart';
import '../data/staff_repository.dart';
import '../domain/staff_models.dart';
import 'staff_tasks_screen.dart';

final staffDashboardProvider = FutureProvider<StaffDashboardData>((ref) {
  return ref.watch(staffRepositoryProvider).getDashboard();
});

final staffDashboardBreakdownProvider =
    FutureProvider<Map<String, dynamic>>((ref) {
  return ref.watch(staffRepositoryProvider).getDashboardBreakdown();
});

final staffAttendanceStatusProvider =
    FutureProvider<AttendanceStatus>((ref) {
  return ref.watch(staffRepositoryProvider).getAttendanceStatus();
});

class StaffDashboardScreen extends ConsumerStatefulWidget {
  const StaffDashboardScreen({super.key});

  @override
  ConsumerState<StaffDashboardScreen> createState() =>
      _StaffDashboardScreenState();
}

class _StaffDashboardScreenState extends ConsumerState<StaffDashboardScreen> {
  Timer? _heartbeatTimer;
  bool _punchBusy = false;

  @override
  void initState() {
    super.initState();
    _heartbeatTimer = Timer.periodic(const Duration(minutes: 5), (_) {
      final status = ref.read(staffAttendanceStatusProvider).asData?.value;
      if (status != null && status.isPunchedIn && !status.isPunchedOut) {
        ref.read(staffRepositoryProvider).sendAttendanceHeartbeat().ignore();
      }
    });
  }

  @override
  void dispose() {
    _heartbeatTimer?.cancel();
    super.dispose();
  }

  Future<void> _togglePunch(AttendanceStatus status) async {
    setState(() => _punchBusy = true);
    try {
      final repo = ref.read(staffRepositoryProvider);
      if (status.isPunchedIn && !status.isPunchedOut) {
        await repo.punchOut();
        if (mounted) showAppSnackBar(context, 'Punched out successfully.');
      } else {
        await repo.punchIn();
        if (mounted) showAppSnackBar(context, 'Punched in successfully.');
      }
      ref.invalidate(staffAttendanceStatusProvider);
      ref.invalidate(staffDashboardProvider);
    } catch (e) {
      if (mounted) showAppSnackBar(context, e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _punchBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;
    final asyncDash = ref.watch(staffDashboardProvider);
    final asyncAtt = ref.watch(staffAttendanceStatusProvider);
    final asyncBreakdown = ref.watch(staffDashboardBreakdownProvider);

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(staffDashboardProvider);
        ref.invalidate(staffAttendanceStatusProvider);
        ref.invalidate(staffDashboardBreakdownProvider);
      },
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
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '${_greetingForNow()},',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: Colors.white.withValues(alpha: 0.82),
                            fontWeight: FontWeight.w500,
                          ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        _titleCase(user?.designation ?? 'Staff Workspace'),
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  user?.name ?? 'Team',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        letterSpacing: -0.3,
                      ),
                ),
                const SizedBox(height: 10),
                StreamBuilder<DateTime>(
                  stream: Stream<DateTime>.periodic(
                    const Duration(seconds: 30),
                    (_) => DateTime.now(),
                  ).asBroadcastStream(),
                  initialData: DateTime.now(),
                  builder: (context, snapshot) {
                    final now = snapshot.data ?? DateTime.now();
                    return Row(
                      children: [
                        Icon(
                          Icons.schedule,
                          size: 14,
                          color: Colors.white.withValues(alpha: 0.8),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          DateFormat('EEEE, dd MMM yyyy • hh:mm a').format(now),
                          style:
                              Theme.of(context).textTheme.labelMedium?.copyWith(
                                    color: Colors.white.withValues(alpha: 0.85),
                                    fontWeight: FontWeight.w500,
                                  ),
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          asyncAtt.when(
            loading: () => const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: LinearProgressIndicator(),
              ),
            ),
            error: (_, _) => const SizedBox.shrink(),
            data: (att) => _AttendanceBanner(
              status: att,
              busy: _punchBusy,
              onToggle: () => _togglePunch(att),
              onOpenAttendance: () => context.push('/staff/attendance'),
            ),
          ),
          const SizedBox(height: 16),
          const SectionHeader(title: 'Quick Actions'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _QuickActionChip(
                icon: Icons.event_available_outlined,
                label: 'Leaves',
                onTap: () => context.push('/staff/leaves'),
              ),
              _QuickActionChip(
                icon: Icons.receipt_long_outlined,
                label: 'Expenses',
                onTap: () => context.push('/staff/expenses'),
              ),
              if (user != null &&
                  (user.can('team.view') || user.isManager || user.isHr))
                _QuickActionChip(
                  icon: Icons.groups_outlined,
                  label: 'Team Roster',
                  onTap: () => context.push('/staff/team'),
                ),
              if (user != null && user.canAccessSales)
                _QuickActionChip(
                  icon: Icons.trending_up,
                  label: 'Sales',
                  onTap: () => context.push('/staff/sales'),
                ),
              if (user != null && user.canAccessMarketing) ...[
                _QuickActionChip(
                  icon: Icons.calendar_month_outlined,
                  label: 'Content',
                  onTap: () => context.push('/staff/content'),
                ),
                _QuickActionChip(
                  icon: Icons.chat_outlined,
                  label: 'WhatsApp',
                  onTap: () => context.push('/staff/whatsapp'),
                ),
                _QuickActionChip(
                  icon: Icons.campaign_outlined,
                  label: 'Marketing',
                  onTap: () => context.push('/staff/marketing'),
                ),
              ],
            ],
          ),
          const SizedBox(height: 20),
          asyncDash.when(
            loading: () => const SkeletonGridView(itemCount: 4),
            error: (e, _) => ErrorStateView(
              error: e,
              onRetry: () => ref.invalidate(staffDashboardProvider),
            ),
            data: (dash) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (user != null && !user.isAdmin) ...[
                  const SectionHeader(title: 'My Tasks'),
                  const SizedBox(height: 10),
                  ref.watch(staffTasksStatsProvider).maybeWhen(
                        data: (stats) {
                          final total =
                              (stats['total'] ?? stats['my_open'] ?? 0)
                                  .toString();
                          final active =
                              (stats['in_progress'] ?? stats['open'] ?? 0)
                                  .toString();
                          final completed =
                              (stats['completed'] ?? 0).toString();
                          final overdue = (stats['overdue'] ?? 0).toString();
                          return GridView.count(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            crossAxisCount: 2,
                            crossAxisSpacing: 12,
                            mainAxisSpacing: 12,
                            childAspectRatio: 1.45,
                            children: [
                              KpiCard(
                                label: 'TOTAL',
                                value: total,
                                icon: Icons.task_alt_outlined,
                                accentColor: AppColors.primary,
                                valueColor: AppColors.primary,
                              ),
                              KpiCard(
                                label: 'ACTIVE',
                                value: active,
                                icon: Icons.pending_actions_outlined,
                                accentColor: AppColors.warning,
                                valueColor: AppColors.warning,
                              ),
                              KpiCard(
                                label: 'COMPLETED',
                                value: completed,
                                icon: Icons.check_circle_outline,
                                accentColor: AppColors.success,
                                valueColor: AppColors.success,
                              ),
                              KpiCard(
                                label: 'OVERDUE',
                                value: overdue,
                                icon: Icons.warning_amber_outlined,
                                accentColor: AppColors.danger,
                                valueColor: AppColors.danger,
                              ),
                            ],
                          );
                        },
                        orElse: () => const SizedBox.shrink(),
                      ),
                ],
                if (dash.kpis.isNotEmpty &&
                    !(user?.isDevelopmentDepartment ?? false)) ...[
                  const SizedBox(height: 20),
                  const SectionHeader(title: 'Overview'),
                  const SizedBox(height: 10),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      childAspectRatio: 1.3,
                    ),
                    itemCount: dash.kpis.length,
                    itemBuilder: (context, index) {
                      final kpi = dash.kpis[index];
                      final style = _kpiStyleFor(kpi.label);
                      return KpiCard(
                        label: kpi.label,
                        value: kpi.value,
                        subtitle: kpi.subtitle,
                        icon: style.icon,
                        accentColor: style.color,
                      );
                    },
                  ),
                ],
                const SizedBox(height: 20),
                asyncBreakdown.maybeWhen(
                  data: (breakdown) {
                    final items = _extractBreakdownItems(breakdown);
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SectionHeader(title: 'Activity Breakdown'),
                            const SizedBox(height: 8),
                            Table(
                              columnWidths: const {
                                0: FlexColumnWidth(2),
                                1: FlexColumnWidth(3),
                              },
                              border: const TableBorder(
                                horizontalInside: BorderSide(
                                  color: AppColors.border,
                                  width: 0.5,
                                ),
                              ),
                              children: [
                                TableRow(
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 8),
                                      child: Text(
                                        'Title',
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelMedium
                                            ?.copyWith(
                                              color: AppColors.textMuted,
                                              fontWeight: FontWeight.w700,
                                            ),
                                      ),
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 8),
                                      child: Text(
                                        'Details',
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelMedium
                                            ?.copyWith(
                                              color: AppColors.textMuted,
                                              fontWeight: FontWeight.w700,
                                            ),
                                      ),
                                    ),
                                  ],
                                ),
                                if (items.isEmpty)
                                  TableRow(
                                    children: [
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 10,
                                        ),
                                        child: Text(
                                          'No data',
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall
                                              ?.copyWith(
                                                color: AppColors.textMuted,
                                              ),
                                        ),
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 10,
                                        ),
                                        child: Text(
                                          '—',
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall
                                              ?.copyWith(
                                                color: AppColors.textMuted,
                                              ),
                                        ),
                                      ),
                                    ],
                                  )
                                else
                                  ...items.map(
                                    (item) => TableRow(
                                      children: [
                                        Padding(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 8,
                                          ),
                                          child: Text(
                                            item.title,
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodySmall
                                                ?.copyWith(
                                                  fontWeight: FontWeight.w600,
                                                ),
                                          ),
                                        ),
                                        Padding(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 8,
                                          ),
                                          child: Text(
                                            item.details,
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodySmall,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                  orElse: () => const SizedBox.shrink(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

List<({String title, String details})> _extractBreakdownItems(
  Map<String, dynamic> breakdown,
) {
  final items = <({String title, String details})>[];
  const ignoredKeys = {'title', 'subtitle', 'heading', 'status', 'success'};

  void addMapEntries(Map<String, dynamic> map, {String? prefix}) {
    for (final entry in map.entries) {
      final keyLower = entry.key.toLowerCase();
      if (prefix == null && ignoredKeys.contains(keyLower)) continue;

      final val = entry.value;
      final label = _titleCase(entry.key.replaceAll('_', ' '));
      final fullLabel = prefix != null ? '$prefix · $label' : label;

      if (val is num || val is String) {
        final text = val.toString().trim();
        if (text.isNotEmpty) {
          items.add((title: fullLabel, details: text));
        }
      } else if (val is Map) {
        addMapEntries(
          Map<String, dynamic>.from(val),
          prefix: fullLabel,
        );
      } else if (val is List) {
        for (final item in val) {
          if (item is Map) {
            final itemMap = Map<String, dynamic>.from(item);
            final itemLabel = (itemMap['label'] ??
                    itemMap['title'] ??
                    itemMap['name'] ??
                    itemMap['category'] ??
                    itemMap['status'] ??
                    itemMap['key'])
                ?.toString()
                .trim();
            final itemValue = (itemMap['value'] ??
                    itemMap['count'] ??
                    itemMap['total'] ??
                    itemMap['amount'] ??
                    itemMap['details'] ??
                    itemMap['percentage'])
                ?.toString()
                .trim();
            if (itemLabel != null &&
                itemLabel.isNotEmpty &&
                itemValue != null &&
                itemValue.isNotEmpty) {
              items.add((title: itemLabel, details: itemValue));
            } else {
              addMapEntries(itemMap, prefix: prefix);
            }
          }
        }
      }
    }
  }

  addMapEntries(breakdown);
  return items;
}

({IconData icon, Color color}) _kpiStyleFor(String label) {
  final l = label.toLowerCase();
  if (l.contains('revenue') || l.contains('paid') || l.contains('income')) {
    return (icon: Icons.payments_outlined, color: AppColors.success);
  }
  if (l.contains('overdue')) {
    return (icon: Icons.warning_amber_outlined, color: AppColors.danger);
  }
  if (l.contains('outstanding') || l.contains('pending')) {
    return (icon: Icons.hourglass_bottom_outlined, color: AppColors.warning);
  }
  if (l.contains('lead')) {
    return (icon: Icons.leaderboard_outlined, color: AppColors.info);
  }
  if (l.contains('convert') || l.contains('won') || l.contains('complet')) {
    return (icon: Icons.check_circle_outline, color: AppColors.success);
  }
  if (l.contains('inactive')) {
    return (icon: Icons.person_off_outlined, color: AppColors.textMuted);
  }
  if (l.contains('customer') || l.contains('client')) {
    return (icon: Icons.people_outline, color: AppColors.primary);
  }
  if (l.contains('task')) {
    return (icon: Icons.task_alt_outlined, color: AppColors.purple);
  }
  if (l.contains('project')) {
    return (icon: Icons.folder_outlined, color: AppColors.secondary);
  }
  return (icon: Icons.insights_outlined, color: AppColors.primary);
}

String _greetingForNow() {
  final hour = DateTime.now().hour;
  if (hour < 12) return 'Good morning';
  if (hour < 17) return 'Good afternoon';
  return 'Good evening';
}

String _titleCase(String value) {
  return value
      .split(' ')
      .where((w) => w.isNotEmpty)
      .map((w) => w[0].toUpperCase() + w.substring(1))
      .join(' ');
}

class _AttendanceBanner extends StatelessWidget {
  const _AttendanceBanner({
    required this.status,
    required this.busy,
    required this.onToggle,
    required this.onOpenAttendance,
  });

  final AttendanceStatus status;
  final bool busy;
  final VoidCallback onToggle;
  final VoidCallback onOpenAttendance;

  @override
  Widget build(BuildContext context) {
    final active = status.isPunchedIn && !status.isPunchedOut;
    final doneForToday = status.isPunchedOut;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: active
              ? [const Color(0xFF0F766E), const Color(0xFF0D9488)]
              : [AppColors.primaryDark, AppColors.primary],
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              onTap: onOpenAttendance,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    active
                        ? 'Shift Active'
                        : doneForToday
                            ? 'Shift Completed'
                            : 'Ready to Start Shift?',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    status.punchInAt != null
                        ? 'In: ${formatDisplayDateTime(status.punchInAt)}'
                        : 'Tap to punch in for today',
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 12),
          if (!doneForToday)
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor:
                    active ? const Color(0xFF0F766E) : AppColors.primary,
                minimumSize: const Size(110, 42),
              ),
              onPressed: busy ? null : onToggle,
              child: busy
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(active ? 'Punch Out' : 'Punch In'),
            ),
        ],
      ),
    );
  }
}

class _QuickActionChip extends StatelessWidget {
  const _QuickActionChip({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ActionChip(
      avatar: Icon(icon, size: 18, color: AppColors.primary),
      label: Text(label),
      onPressed: onTap,
    );
  }
}

