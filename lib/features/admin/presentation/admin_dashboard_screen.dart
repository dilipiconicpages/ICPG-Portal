import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../auth/presentation/auth_provider.dart';
import '../../staff/domain/staff_models.dart';
import '../data/admin_repository.dart';
import 'admin_crm_screen.dart';
import 'admin_finance_screen.dart';
import 'admin_leads_extras_screen.dart';
import 'admin_marketing_screen.dart';
import 'admin_operations_screen.dart';
import 'admin_whatsapp_screen.dart';

final adminDashboardProvider = FutureProvider<StaffDashboardData>((ref) {
  return ref.watch(adminRepositoryProvider).getDashboard();
});

final adminDashboardBreakdownProvider =
    FutureProvider<Map<String, dynamic>>((ref) {
  return ref.watch(adminRepositoryProvider).getDashboardBreakdown();
});

final _adminDashLeadStatsProvider =
    FutureProvider.autoDispose<Map<String, dynamic>>((ref) {
  return ref.watch(adminRepositoryProvider).getLeadStats();
});

final _adminDashFollowupsProvider =
    FutureProvider.autoDispose<Map<String, dynamic>>((ref) {
  return ref.watch(adminRepositoryProvider).getFollowups();
});

final _adminDashTaskStatsProvider =
    FutureProvider.autoDispose<Map<String, dynamic>>((ref) {
  return ref.watch(adminRepositoryProvider).getTasksStats();
});

final _adminDashTeamTodayProvider =
    FutureProvider.autoDispose<Map<String, dynamic>>((ref) {
  return ref.watch(adminRepositoryProvider).getTeamTodaySummary();
});

class AdminDashboardScreen extends ConsumerWidget {
  const AdminDashboardScreen({super.key});

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  String _formatAdminKpiValue(String raw) {
    final trimmed = raw.trim();
    final hasRupee = trimmed.startsWith('₹');
    final cleaned = trimmed.replaceAll(RegExp(r'[₹,\s]'), '');
    final numVal = double.tryParse(cleaned);
    if (numVal == null || numVal.abs() < 1000) return raw;
    final k = numVal / 1000;
    final formatted = (k * 10).round() % 10 == 0
        ? '${k.round()}K'
        : '${k.toStringAsFixed(1)}K';
    return hasRupee ? '₹$formatted' : formatted;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).user;
    final asyncDash = ref.watch(adminDashboardProvider);
    final asyncBreakdown = ref.watch(adminDashboardBreakdownProvider);
    final asyncInvoices = ref.watch(adminInvoicesProvider);
    final asyncExpenses = ref.watch(adminExpensesProvider(false));

    final firstName = (user?.name ?? 'Admin').trim().split(' ').first;

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(adminDashboardProvider);
        ref.invalidate(adminDashboardBreakdownProvider);
        ref.invalidate(adminLookupsProvider);
        ref.invalidate(adminInvoicesProvider);
        ref.invalidate(adminExpensesProvider(false));
        ref.invalidate(_adminDashTeamTodayProvider);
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
                  children: [
                    Text(
                      '${_greeting()},',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 13,
                      ),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        (user?.designation ?? user?.role ?? 'Admin')
                            .toString(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  user?.name ?? firstName,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(
                      Icons.schedule,
                      size: 13,
                      color: Colors.white70,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      DateFormat('EEEE, dd MMM yyyy • hh:mm a')
                          .format(DateTime.now()),
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          asyncDash.when(
            loading: () => const LoadingView(),
            error: (e, _) => ErrorStateView(
              error: e,
              onRetry: () => ref.invalidate(adminDashboardProvider),
            ),
            data: (dash) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (dash.kpis.isNotEmpty) ...[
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
                      final style = _adminKpiStyleFor(kpi.label);
                      return KpiCard(
                        label: kpi.label,
                        value: _formatAdminKpiValue(kpi.value),
                        subtitle: kpi.subtitle,
                        icon: style.icon,
                        accentColor: style.color,
                      );
                    },
                  ),
                ],
                const SizedBox(height: 18),
                const Text(
                  'Jump back in',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _JumpChip(
                        icon: Icons.trending_up,
                        label: 'Leads',
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const AdminCrmScreen(),
                          ),
                        ),
                      ),
                      _JumpChip(
                        icon: Icons.people_outline,
                        label: 'Customers',
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const AdminCrmScreen(),
                          ),
                        ),
                      ),
                      _JumpChip(
                        icon: Icons.receipt_long_outlined,
                        label: 'Invoices',
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const AdminFinanceScreen(),
                          ),
                        ),
                      ),
                      _JumpChip(
                        icon: Icons.account_balance_wallet_outlined,
                        label: 'Expenses',
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const AdminFinanceScreen(),
                          ),
                        ),
                      ),
                      _JumpChip(
                        icon: Icons.task_alt_outlined,
                        label: 'Tasks',
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const AdminOperationsScreen(),
                          ),
                        ),
                      ),
                      _JumpChip(
                        icon: Icons.folder_outlined,
                        label: 'Projects',
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const AdminOperationsScreen(),
                          ),
                        ),
                      ),
                      _JumpChip(
                        icon: Icons.mark_email_read_outlined,
                        label: 'Email Marketing',
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const AdminMarketingScreen(),
                          ),
                        ),
                      ),
                      _JumpChip(
                        icon: Icons.chat_outlined,
                        label: 'WhatsApp',
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const AdminWhatsAppScreen(),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          asyncBreakdown.maybeWhen(
            data: (breakdown) {
              var revExp = (breakdown['revenue_vs_expenses'] as List?)
                      ?.whereType<Map>()
                      .map((e) => Map<String, dynamic>.from(e))
                      .toList() ??
                  const <Map<String, dynamic>>[];
              if (revExp.isEmpty) {
                final invoices = asyncInvoices.maybeWhen(
                  data: (v) => v,
                  orElse: () => const [],
                );
                final expenses = asyncExpenses.maybeWhen(
                  data: (v) => v,
                  orElse: () => const [],
                );
                if (invoices.isNotEmpty || expenses.isNotEmpty) {
                  final now = DateTime.now();
                  final months = List.generate(6, (i) {
                    final d = DateTime(now.year, now.month - (5 - i), 1);
                    return (
                      key: '${d.year}-${d.month.toString().padLeft(2, '0')}',
                      label: DateFormat('MMM').format(d),
                    );
                  });
                  final revByMonth = <String, double>{
                    for (final m in months) m.key: 0,
                  };
                  final expByMonth = <String, double>{
                    for (final m in months) m.key: 0,
                  };
                  for (final inv in invoices) {
                    if (inv.status.toLowerCase() == 'cancelled') continue;
                    final rawDate = inv.issueDate ?? inv.dueDate;
                    final dt =
                        rawDate != null ? DateTime.tryParse(rawDate) : null;
                    if (dt == null) continue;
                    final key =
                        '${dt.year}-${dt.month.toString().padLeft(2, '0')}';
                    if (revByMonth.containsKey(key)) {
                      final rev = inv.paidAmount > 0
                          ? inv.paidAmount
                          : (inv.status.toLowerCase() == 'paid'
                              ? inv.totalAmount
                              : 0.0);
                      revByMonth[key] = revByMonth[key]! + rev;
                    }
                  }
                  for (final exp in expenses) {
                    if (exp.status.toLowerCase() == 'rejected') continue;
                    final dt = exp.expenseDate != null
                        ? DateTime.tryParse(exp.expenseDate!)
                        : null;
                    if (dt == null) continue;
                    final key =
                        '${dt.year}-${dt.month.toString().padLeft(2, '0')}';
                    if (expByMonth.containsKey(key)) {
                      expByMonth[key] = expByMonth[key]! + exp.amount;
                    }
                  }
                  final hasAny = revByMonth.values.any((v) => v > 0) ||
                      expByMonth.values.any((v) => v > 0);
                  if (hasAny) {
                    revExp = months
                        .map(
                          (m) => <String, dynamic>{
                            'month': m.label,
                            'revenue': revByMonth[m.key] ?? 0,
                            'expenses': expByMonth[m.key] ?? 0,
                          },
                        )
                        .toList();
                  }
                }
              }
              final pipelineFromApi = ref
                  .watch(_adminDashLeadStatsProvider)
                  .maybeWhen(
                    data: (stats) {
                      final byStatus = stats['by_status'] is Map
                          ? Map<String, dynamic>.from(
                              stats['by_status'] as Map,
                            )
                          : <String, dynamic>{};
                      return byStatus.entries
                          .map((e) => {'stage': e.key, 'count': e.value})
                          .toList();
                    },
                    orElse: () => const <Map<String, dynamic>>[],
                  );
              final pipeline = (breakdown['lead_pipeline'] as List?)
                      ?.whereType<Map>()
                      .map((e) => Map<String, dynamic>.from(e))
                      .toList() ??
                  pipelineFromApi;

              final followupsFromApi = ref
                  .watch(_adminDashFollowupsProvider)
                  .maybeWhen(
                    data: (f) => (f['upcomingFollowups'] as List?)
                            ?.whereType<Map>()
                            .map((e) => Map<String, dynamic>.from(e))
                            .toList() ??
                        const <Map<String, dynamic>>[],
                    orElse: () => const <Map<String, dynamic>>[],
                  );
              final followups = (breakdown['upcoming_followups'] as List?)
                      ?.whereType<Map>()
                      .map((e) => Map<String, dynamic>.from(e))
                      .toList() ??
                  followupsFromApi;
              final activities = (breakdown['recent_activity'] as List?)
                      ?.whereType<Map>()
                      .map((e) => Map<String, dynamic>.from(e))
                      .toList() ??
                  const <Map<String, dynamic>>[];
              var topCustomers = (breakdown['top_customers'] as List?)
                      ?.whereType<Map>()
                      .map((e) => Map<String, dynamic>.from(e))
                      .toList() ??
                  const <Map<String, dynamic>>[];
              final liveInvoices = asyncInvoices.maybeWhen(
                data: (v) => v,
                orElse: () => const [],
              );
              if (topCustomers.isEmpty && liveInvoices.isNotEmpty) {
                final byCustomer = <String, double>{};
                for (final inv in liveInvoices) {
                  if (inv.status.toLowerCase() == 'cancelled') continue;
                  final paid = inv.paidAmount > 0
                      ? inv.paidAmount
                      : (inv.status.toLowerCase() == 'paid'
                          ? inv.totalAmount
                          : 0.0);
                  if (paid <= 0) continue;
                  final name = (inv.customerName ?? 'Customer').trim();
                  byCustomer[name] = (byCustomer[name] ?? 0) + paid;
                }
                final sorted = byCustomer.entries.toList()
                  ..sort((a, b) => b.value.compareTo(a.value));
                topCustomers = sorted
                    .take(5)
                    .map(
                      (e) => <String, dynamic>{
                        'name': e.key,
                        'total_paid': e.value,
                      },
                    )
                    .toList();
              }

              var invoiceStatus = breakdown['invoice_status'] is Map
                  ? Map<String, dynamic>.from(
                      breakdown['invoice_status'] as Map,
                    )
                  : <String, dynamic>{};
              final invoiceStatusAllZero = invoiceStatus.isNotEmpty &&
                  ['invoiced', 'collected', 'outstanding', 'overdue'].every(
                    (k) => (num.tryParse('${invoiceStatus[k] ?? 0}') ?? 0) == 0,
                  );
              if ((invoiceStatus.isEmpty || invoiceStatusAllZero) &&
                  liveInvoices.isNotEmpty) {
                final now = DateTime.now();
                var invoiced = 0.0;
                var collected = 0.0;
                var outstanding = 0.0;
                var overdue = 0.0;
                for (final inv in liveInvoices) {
                  if (inv.status.toLowerCase() == 'cancelled') continue;
                  invoiced += inv.totalAmount;
                  collected += inv.paidAmount;
                  outstanding += inv.dueAmount;
                  final due =
                      inv.dueDate != null ? DateTime.tryParse(inv.dueDate!) : null;
                  if (inv.dueAmount > 0 &&
                      (inv.status.toLowerCase() == 'overdue' ||
                          (due != null && due.isBefore(now)))) {
                    overdue += inv.dueAmount;
                  }
                }
                invoiceStatus = {
                  'invoiced': _formatAdminKpiValue('₹${invoiced.round()}'),
                  'collected': _formatAdminKpiValue('₹${collected.round()}'),
                  'outstanding': _formatAdminKpiValue('₹${outstanding.round()}'),
                  'overdue': _formatAdminKpiValue('₹${overdue.round()}'),
                };
              }

              return Column(
                children: [
                  _RevenueVsExpensesCard(items: revExp),
                  const SizedBox(height: 12),
                  _LeadPipelineCard(items: pipeline),
                  const SizedBox(height: 12),
                  _UpcomingFollowupsCard(
                    items: followups,
                    onViewAll: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const AdminFollowupsCalendarScreen(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _RecentActivityCard(items: activities),
                  const SizedBox(height: 12),
                  _TopCustomersCard(items: topCustomers),
                  const SizedBox(height: 12),
                  _InvoiceStatusCard(
                    data: invoiceStatus,
                    onOpenInvoices: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const AdminFinanceScreen(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _MyTasksSummaryCard(
                    data: breakdown['my_tasks'] is Map
                        ? Map<String, dynamic>.from(
                            breakdown['my_tasks'] as Map,
                          )
                        : ref.watch(_adminDashTaskStatsProvider).maybeWhen(
                              data: (s) => {
                                'total': s['total'] ?? s['my_open'] ?? 0,
                                'active': s['in_progress'] ?? s['open'] ?? 0,
                                'completed': s['completed'] ?? 0,
                                'overdue': s['overdue'] ?? 0,
                              },
                              orElse: () => const {},
                            ),
                    onOpenTasks: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const AdminOperationsScreen(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Builder(
                    builder: (_) {
                      final rawTeam = breakdown['team_today'] is Map
                          ? Map<String, dynamic>.from(
                              breakdown['team_today'] as Map,
                            )
                          : <String, dynamic>{};
                      final allZero = ['present', 'late', 'on_leave', 'pending_leaves']
                          .every((k) => (num.tryParse('${rawTeam[k] ?? 0}') ?? 0) == 0);
                      final teamData = (rawTeam.isEmpty || allZero)
                          ? ref.watch(_adminDashTeamTodayProvider).maybeWhen(
                                data: (v) => v,
                                orElse: () => rawTeam,
                              )
                          : rawTeam;
                      return _TeamTodayCard(data: teamData);
                    },
                  ),
                ],
              );
            },
            orElse: () => const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}

({IconData icon, Color color}) _adminKpiStyleFor(String label) {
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
  return (icon: Icons.analytics_outlined, color: AppColors.primary);
}

({Color bg, Color border, Color fg}) _pastelForIndex(int index) {
  const palettes = [
    (
      bg: Color(0xFFECFDF5),
      border: Color(0xFFA7F3D0),
      fg: Color(0xFF047857),
    ),
    (
      bg: Color(0xFFFEF9C3),
      border: Color(0xFFFDE68A),
      fg: Color(0xFFB45309),
    ),
    (
      bg: Color(0xFFEEF2FF),
      border: Color(0xFFC7D2FE),
      fg: Color(0xFF3730A3),
    ),
    (
      bg: Color(0xFFE0F2FE),
      border: Color(0xFFBAE6FD),
      fg: Color(0xFF0369A1),
    ),
    (
      bg: Color(0xFFFEF2F2),
      border: Color(0xFFFECACA),
      fg: Color(0xFFB91C1C),
    ),
    (
      bg: Color(0xFFF0FDF4),
      border: Color(0xFFBBF7D0),
      fg: Color(0xFF15803D),
    ),
  ];
  return palettes[index % palettes.length];
}

class _PastelKpiBox extends StatelessWidget {
  const _PastelKpiBox({
    required this.label,
    required this.value,
    this.subtitle,
    required this.bg,
    required this.border,
    required this.fg,
  });

  final String label;
  final String value;
  final String? subtitle;
  final Color bg;
  final Color border;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: fg,
              letterSpacing: 0.4,
            ),
          ),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: fg,
            ),
          ),
          if (subtitle != null && subtitle!.isNotEmpty)
            Text(
              subtitle!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11,
                color: AppColors.textMuted,
              ),
            )
          else
            const SizedBox.shrink(),
        ],
      ),
    );
  }
}

class _JumpChip extends StatelessWidget {
  const _JumpChip({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ActionChip(
        avatar: Icon(icon, size: 16, color: AppColors.textPrimary),
        label: Text(
          label,
          style: const TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 12,
          ),
        ),
        backgroundColor: Colors.white,
        side: const BorderSide(color: AppColors.border),
        onPressed: onTap,
      ),
    );
  }
}

class _RevenueVsExpensesCard extends StatelessWidget {
  const _RevenueVsExpensesCard({required this.items});

  final List<Map<String, dynamic>> items;

  @override
  Widget build(BuildContext context) {
    final maxVal = items.fold<double>(1, (prev, e) {
      final rev = (e['revenue'] as num?)?.toDouble() ?? 0;
      final exp = (e['expenses'] as num?)?.toDouble() ?? 0;
      return [prev, rev, exp].reduce((a, b) => a > b ? a : b);
    });

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Revenue vs expenses',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        'Last 6 months',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                if (items.isNotEmpty) ...[
                  _LegendDot(color: AppColors.primary, label: 'Rev'),
                  const SizedBox(width: 10),
                  _LegendDot(color: AppColors.warning, label: 'Exp'),
                ],
              ],
            ),
            const SizedBox(height: 14),
            if (items.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Center(
                  child: Text(
                    'No revenue/expense data yet.',
                    style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                  ),
                ),
              )
            else
              SizedBox(
                height: 120,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: items.take(6).map((e) {
                    final label = (e['month'] ?? e['label'] ?? '').toString();
                    final rev = (e['revenue'] as num?)?.toDouble() ?? 0;
                    final exp = (e['expenses'] as num?)?.toDouble() ?? 0;
                    return Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Container(
                              width: 10,
                              height: (rev / maxVal) * 86 + 4,
                              decoration: BoxDecoration(
                                color: AppColors.primary,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                            const SizedBox(width: 4),
                            Container(
                              width: 10,
                              height: (exp / maxVal) * 86 + 4,
                              decoration: BoxDecoration(
                                color: AppColors.warning,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          label,
                          style: const TextStyle(
                            fontSize: 10,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                    );
                  }).toList(),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
        ),
      ],
    );
  }
}

class _LeadPipelineCard extends StatelessWidget {
  const _LeadPipelineCard({required this.items});

  final List<Map<String, dynamic>> items;

  String _formatLabel(String raw) {
    final words = raw
        .replaceAll('_', ' ')
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty);
    return words
        .map((w) => w[0].toUpperCase() + w.substring(1).toLowerCase())
        .join(' ');
  }

  @override
  Widget build(BuildContext context) {
    const stageColors = [
      Color(0xFF2563EB),
      Color(0xFF0891B2),
      Color(0xFFD97706),
      Color(0xFF7C3AED),
      Color(0xFF16A34A),
      Color(0xFFDC2626),
    ];

    final maxCount = items.fold<int>(1, (prev, e) {
      final c = (e['count'] as num?)?.toInt() ?? 0;
      return c > prev ? c : prev;
    });
    final totalCount = items.fold<int>(
      0,
      (prev, e) => prev + ((e['count'] as num?)?.toInt() ?? 0),
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Lead pipeline',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
                if (totalCount > 0)
                  Text(
                    '$totalCount total',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textMuted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (items.isEmpty)
              const Text(
                'No pipeline data yet.',
                style: TextStyle(color: AppColors.textMuted, fontSize: 12),
              )
            else
              ...items.asMap().entries.map((entry) {
                final idx = entry.key;
                final s = entry.value;
                final label = _formatLabel(
                  (s['stage'] ?? s['status'] ?? 'Stage').toString(),
                );
                final count = (s['count'] as num?)?.toInt() ?? 0;
                final color = stageColors[idx % stageColors.length];
                final ratio = count == 0
                    ? 0.0
                    : (count / maxCount).clamp(0.03, 1.0);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: color,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Text(
                            '$count',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Container(
                        height: 6,
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: AppColors.border.withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(99),
                        ),
                        alignment: Alignment.centerLeft,
                        child: FractionallySizedBox(
                          widthFactor: ratio,
                          child: Container(
                            decoration: BoxDecoration(
                              color: color,
                              borderRadius: BorderRadius.circular(99),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}

class _DashCardHeader extends StatelessWidget {
  const _DashCardHeader({
    required this.icon,
    required this.color,
    required this.title,
    this.trailing,
  });

  final IconData icon;
  final Color color;
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 17, color: color),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}

class _DashEmptyRow extends StatelessWidget {
  const _DashEmptyRow({required this.icon, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
      decoration: BoxDecoration(
        color: AppColors.surfaceMuted.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 16, color: AppColors.textMuted),
          const SizedBox(width: 8),
          Text(
            message,
            style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _UpcomingFollowupsCard extends StatelessWidget {
  const _UpcomingFollowupsCard({
    required this.items,
    required this.onViewAll,
  });

  final List<Map<String, dynamic>> items;
  final VoidCallback onViewAll;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _DashCardHeader(
              icon: Icons.event_available_outlined,
              color: AppColors.primary,
              title: 'Upcoming follow-ups',
              trailing: TextButton(
                onPressed: onViewAll,
                child: const Text('View all'),
              ),
            ),
            const SizedBox(height: 8),
            if (items.isEmpty)
              const _DashEmptyRow(
                icon: Icons.event_note_outlined,
                message: 'No upcoming follow-ups scheduled',
              )
            else
              ...items.take(4).map(
                    (f) => ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text((f['lead_name'] ?? 'Lead').toString()),
                      subtitle: Text(
                        (f['date_label'] ?? f['followup_date'] ?? '')
                            .toString(),
                      ),
                    ),
                  ),
          ],
        ),
      ),
    );
  }
}

class _RecentActivityCard extends StatelessWidget {
  const _RecentActivityCard({required this.items});

  final List<Map<String, dynamic>> items;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: SizedBox(
        width: double.infinity,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _DashCardHeader(
                icon: Icons.history_rounded,
                color: AppColors.info,
                title: 'Recent activity',
              ),
              const SizedBox(height: 10),
              if (items.isEmpty)
                const _DashEmptyRow(
                  icon: Icons.bolt_outlined,
                  message: 'No recent activity yet',
                )
            else
              ...items.take(4).map(
                    (a) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Padding(
                            padding: EdgeInsets.only(top: 5, right: 8),
                            child: Icon(
                              Icons.circle,
                              size: 7,
                              color: AppColors.primary,
                            ),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  (a['title'] ?? a['description'] ?? '')
                                      .toString(),
                                  style: const TextStyle(fontSize: 12),
                                ),
                                if ((a['time_ago'] ?? a['created_at'] ?? '')
                                    .toString()
                                    .isNotEmpty)
                                  Text(
                                    (a['time_ago'] ?? a['created_at'])
                                        .toString(),
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: AppColors.textMuted,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
          ],
        ),
      ),
      ),
    );
  }
}

class _TopCustomersCard extends StatelessWidget {
  const _TopCustomersCard({required this.items});

  final List<Map<String, dynamic>> items;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: SizedBox(
        width: double.infinity,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _DashCardHeader(
                icon: Icons.emoji_events_outlined,
                color: AppColors.success,
                title: 'Top paying customers',
              ),
              const SizedBox(height: 10),
              if (items.isEmpty)
                const _DashEmptyRow(
                  icon: Icons.payments_outlined,
                  message: 'No customer payment data yet',
                )
            else
              ...items.take(5).toList().asMap().entries.map((entry) {
                final idx = entry.key + 1;
                final c = entry.value;
                final name = (c['name'] ?? 'Customer').toString();
                final company = (c['company'] ?? '').toString();
                final rawTotal =
                    (c['total_paid'] ?? c['amount'] ?? 0) as num;
                final total = rawTotal >= 1000
                    ? '₹${(rawTotal / 1000).toStringAsFixed(rawTotal % 1000 == 0 ? 0 : 1)}K'
                    : '₹${rawTotal.round()}';
                final badgeBg = idx == 1
                    ? const Color(0xFFFEF3C7)
                    : idx == 2
                        ? const Color(0xFFF1F5F9)
                        : const Color(0xFFFFEDD5);
                final badgeFg = idx == 1
                    ? const Color(0xFFB45309)
                    : idx == 2
                        ? const Color(0xFF475569)
                        : const Color(0xFFC2410C);
                return ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    radius: 14,
                    backgroundColor: badgeBg,
                    child: Text(
                      '#$idx',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: badgeFg,
                      ),
                    ),
                  ),
                  title: Text(
                    name,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: company.isNotEmpty ? Text(company) : null,
                  trailing: Text(
                    total,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.success,
                    ),
                  ),
                );
              }),
          ],
        ),
      ),
      ),
    );
  }
}

class _InvoiceStatusCard extends StatelessWidget {
  const _InvoiceStatusCard({
    required this.data,
    required this.onOpenInvoices,
  });

  final Map<String, dynamic> data;
  final VoidCallback onOpenInvoices;

  @override
  Widget build(BuildContext context) {
    final invoiced = (data['invoiced'] ?? 0).toString();
    final collected = (data['collected'] ?? 0).toString();
    final outstanding = (data['outstanding'] ?? 0).toString();
    final overdue = (data['overdue'] ?? 0).toString();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _DashCardHeader(
              icon: Icons.receipt_long_outlined,
              color: AppColors.primary,
              title: 'Invoice status',
              trailing: TextButton(
                onPressed: onOpenInvoices,
                child: const Text('Open invoices'),
              ),
            ),
            const SizedBox(height: 8),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 1.45,
              children: [
                KpiCard(
                  label: 'INVOICED',
                  value: invoiced,
                  icon: Icons.receipt_long_outlined,
                  accentColor: AppColors.primary,
                  valueColor: AppColors.primary,
                ),
                KpiCard(
                  label: 'COLLECTED',
                  value: collected,
                  icon: Icons.payments_outlined,
                  accentColor: AppColors.success,
                  valueColor: AppColors.success,
                ),
                KpiCard(
                  label: 'OUTSTANDING',
                  value: outstanding,
                  icon: Icons.hourglass_bottom_outlined,
                  accentColor: AppColors.warning,
                  valueColor: AppColors.warning,
                ),
                KpiCard(
                  label: 'OVERDUE',
                  value: overdue,
                  icon: Icons.warning_amber_outlined,
                  accentColor: AppColors.danger,
                  valueColor: AppColors.danger,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MyTasksSummaryCard extends StatelessWidget {
  const _MyTasksSummaryCard({
    required this.data,
    required this.onOpenTasks,
  });

  final Map<String, dynamic> data;
  final VoidCallback onOpenTasks;

  @override
  Widget build(BuildContext context) {
    final total = (data['total'] ?? 0).toString();
    final active = (data['active'] ?? 0).toString();
    final completed = (data['completed'] ?? 0).toString();
    final overdue = (data['overdue'] ?? 0).toString();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'My tasks',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
                TextButton(
                  onPressed: onOpenTasks,
                  child: const Text('Open tasks'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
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
            ),
          ],
        ),
      ),
    );
  }
}

class _TeamTodayCard extends StatelessWidget {
  const _TeamTodayCard({required this.data});

  final Map<String, dynamic> data;

  @override
  Widget build(BuildContext context) {
    final present = (data['present'] ?? 0).toString();
    final late = (data['late'] ?? 0).toString();
    final onLeave = (data['on_leave'] ?? 0).toString();
    final pendingLeaves = (data['pending_leaves'] ?? 0).toString();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _DashCardHeader(
              icon: Icons.groups_outlined,
              color: AppColors.primary,
              title: 'Team today',
            ),
            const SizedBox(height: 12),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 1.45,
              children: [
                KpiCard(
                  label: 'PRESENT',
                  value: present,
                  icon: Icons.check_circle_outline,
                  accentColor: AppColors.success,
                  valueColor: AppColors.success,
                ),
                KpiCard(
                  label: 'LATE',
                  value: late,
                  icon: Icons.schedule_outlined,
                  accentColor: AppColors.warning,
                  valueColor: AppColors.warning,
                ),
                KpiCard(
                  label: 'ON LEAVE',
                  value: onLeave,
                  icon: Icons.beach_access_outlined,
                  accentColor: AppColors.primary,
                  valueColor: AppColors.primary,
                ),
                KpiCard(
                  label: 'PENDING LEAVES',
                  value: pendingLeaves,
                  icon: Icons.pending_actions_outlined,
                  accentColor: AppColors.danger,
                  valueColor: AppColors.danger,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
