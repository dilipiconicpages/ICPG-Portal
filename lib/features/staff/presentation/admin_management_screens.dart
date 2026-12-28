import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/config/env.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/network/api_response.dart';
import '../../../core/widgets/common_widgets.dart';
import '../data/staff_repository.dart';

final adminDailySheetProvider = FutureProvider.family<
    Map<String, dynamic>, ({String date, String search})>((ref, params) {
  return ref.watch(staffRepositoryProvider).getAdminAttendanceDaily(
        date: params.date,
        search: params.search,
      );
});

final adminMonthlySummaryProvider =
    FutureProvider.family<Map<String, dynamic>, ({int year, int month})>(
        (ref, params) {
  return ref.watch(staffRepositoryProvider).getAdminAttendanceMonthly(
        year: params.year,
        month: params.month,
      );
});

final adminLeaveBalancesProvider =
    FutureProvider<List<Map<String, dynamic>>>((ref) {
  return ref.watch(staffRepositoryProvider).getAdminLeaveBalances();
});

class AdminDailySheetScreen extends ConsumerStatefulWidget {
  const AdminDailySheetScreen({super.key});

  @override
  ConsumerState<AdminDailySheetScreen> createState() =>
      _AdminDailySheetScreenState();
}

class _AdminDailySheetScreenState extends ConsumerState<AdminDailySheetScreen> {
  DateTime _selectedDate = DateTime.now();
  String _search = '';
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dateStr = DateFormat('yyyy-MM-dd').format(_selectedDate);
    final queryKey = (date: dateStr, search: _search);
    final asyncDaily = ref.watch(adminDailySheetProvider(queryKey));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Daily Sheet'),
        actions: [
          IconButton(
            icon: const Icon(Icons.calendar_today_outlined),
            onPressed: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: _selectedDate,
                firstDate: DateTime(2024),
                lastDate: DateTime.now().add(const Duration(days: 365)),
              );
              if (picked != null) setState(() => _selectedDate = picked);
            },
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.invalidate(adminDailySheetProvider(queryKey)),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchCtrl,
                    decoration: InputDecoration(
                      hintText: 'Search name, email, emp id...',
                      prefixIcon: const Icon(Icons.search, size: 20),
                      isDense: true,
                      suffixIcon: _search.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear, size: 18),
                              onPressed: () {
                                _searchCtrl.clear();
                                setState(() => _search = '');
                              },
                            )
                          : null,
                    ),
                    onSubmitted: (v) => setState(() => _search = v.trim()),
                  ),
                ),
                const SizedBox(width: 8),
                Chip(
                  label: Text(DateFormat('dd MMM yyyy').format(_selectedDate)),
                ),
              ],
            ),
          ),
          Expanded(
            child: asyncDaily.when(
              loading: () => const SkeletonListView(),
              error: (e, _) => ErrorStateView(
                error: e,
                onRetry: () =>
                    ref.invalidate(adminDailySheetProvider(queryKey)),
              ),
              data: (data) {
                final summary = asMap(
                  data['summary'] ?? data['stats'] ?? data['counts'],
                );
                final records = extractMapList(
                  data,
                  keys: const [
                    'records',
                    'employees',
                    'attendance',
                    'sheet',
                    'data',
                    'items',
                  ],
                );
                return RefreshIndicator(
                  onRefresh: () async =>
                      ref.invalidate(adminDailySheetProvider(queryKey)),
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      if (summary.isNotEmpty) ...[
                        SizedBox(
                          height: 70,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: summary.entries.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(width: 10),
                            itemBuilder: (context, idx) {
                              final e = summary.entries.elementAt(idx);
                              final label = e.key
                                  .replaceAll('_', ' ')
                                  .toUpperCase();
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
                                      ),
                                    ),
                                    Text(
                                      label,
                                      style: const TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.textMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      if (records.isEmpty)
                        const EmptyStateView(
                          title: 'No attendance records',
                          subtitle:
                              'No team attendance entries found for this date.',
                          icon: Icons.event_busy_outlined,
                        )
                      else
                        ...records.map((r) {
                          final userMap = asMap(r['user'] ?? r['employee']);
                          final name = asString(
                            r['name'] ??
                                r['employee_name'] ??
                                r['user_name'] ??
                                userMap['name'] ??
                                'Employee',
                          );
                          final empId = asString(
                            r['employee_code'] ??
                                r['emp_id'] ??
                                r['code'] ??
                                userMap['emp_id'],
                          );
                          final dept = asString(
                            r['department'] ?? userMap['department'],
                          );
                          final avatarUrl = asString(
                            userMap['avatar_url'] ??
                                userMap['avatar'] ??
                                r['avatar_url'] ??
                                r['avatar'],
                          );
                          final initials = name
                              .trim()
                              .split(' ')
                              .where((w) => w.isNotEmpty)
                              .take(2)
                              .map((w) => w[0].toUpperCase())
                              .join();
                          final attMap = asMap(r['attendance'] ?? r['record']);
                          final status = asString(
                            r['status'] ?? attMap['status'],
                            fallback: 'Unmarked',
                          );
                          final checkIn = asString(
                            r['check_in'] ??
                                r['punch_in'] ??
                                attMap['check_in'] ??
                                attMap['punch_in'] ??
                                attMap['in_time'],
                            fallback: '—',
                          );
                          final checkOut = asString(
                            r['check_out'] ??
                                r['punch_out'] ??
                                attMap['check_out'] ??
                                attMap['punch_out'] ??
                                attMap['out_time'],
                            fallback: '—',
                          );
                          final hours = asString(
                            r['hours'] ??
                                r['worked_hours'] ??
                                attMap['hours'] ??
                                attMap['worked_hours'],
                            fallback: '—',
                          );
                          return Card(
                            margin: const EdgeInsets.only(bottom: 10),
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      CircleAvatar(
                                        radius: 18,
                                        backgroundColor: AppColors.primary
                                            .withValues(alpha: 0.1),
                                        backgroundImage: avatarUrl.isNotEmpty
                                            ? CachedNetworkImageProvider(
                                                Env.resolveUrl(avatarUrl),
                                              )
                                            : null,
                                        child: avatarUrl.isNotEmpty
                                            ? null
                                            : Text(
                                                initials.isEmpty
                                                    ? 'E'
                                                    : initials,
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w700,
                                                  color: AppColors.primary,
                                                ),
                                              ),
                                      ),
                                      const SizedBox(width: 10),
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
                                            if (empId.isNotEmpty ||
                                                dept.isNotEmpty)
                                              Text(
                                                [empId, dept]
                                                    .where((s) => s.isNotEmpty)
                                                    .join(' • '),
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  color: AppColors.textMuted,
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                      StatusBadge(status: status),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'In: $checkIn  •  Out: $checkOut  •  Hours: $hours',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class AdminMonthlySummaryScreen extends ConsumerStatefulWidget {
  const AdminMonthlySummaryScreen({super.key});

  @override
  ConsumerState<AdminMonthlySummaryScreen> createState() =>
      _AdminMonthlySummaryScreenState();
}

class _AdminMonthlySummaryScreenState
    extends ConsumerState<AdminMonthlySummaryScreen> {
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);

  @override
  Widget build(BuildContext context) {
    final key = (year: _month.year, month: _month.month);
    final asyncMonthly = ref.watch(adminMonthlySummaryProvider(key));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Monthly Summary'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () =>
                ref.invalidate(adminMonthlySummaryProvider(key)),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  icon: const Icon(Icons.chevron_left),
                  onPressed: () => setState(() {
                    _month = DateTime(_month.year, _month.month - 1);
                  }),
                ),
                Text(
                  DateFormat('MMMM yyyy').format(_month),
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.chevron_right),
                  onPressed: () => setState(() {
                    _month = DateTime(_month.year, _month.month + 1);
                  }),
                ),
              ],
            ),
          ),
          Expanded(
            child: asyncMonthly.when(
              loading: () => const SkeletonListView(),
              error: (e, _) => ErrorStateView(
                error: e,
                onRetry: () =>
                    ref.invalidate(adminMonthlySummaryProvider(key)),
              ),
              data: (data) {
                final items = extractMapList(
                  data,
                  keys: const [
                    'employees',
                    'summary',
                    'records',
                    'data',
                    'items',
                  ],
                );
                if (items.isEmpty) {
                  return const EmptyStateView(
                    title: 'No monthly summary',
                    subtitle: 'No team attendance data for this month.',
                    icon: Icons.calendar_month_outlined,
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, idx) {
                    final r = items[idx];
                    final userMap = asMap(r['user'] ?? r['employee']);
                    final summaryMap = asMap(r['summary'] ?? r['counts']);
                    final name = asString(
                      r['name'] ??
                          r['employee_name'] ??
                          userMap['name'] ??
                          'Employee',
                    );
                    final empId = asString(
                      r['emp_id'] ?? r['employee_code'] ?? userMap['emp_id'],
                    );
                    final deptRaw = asString(
                      r['department'] ?? userMap['department'],
                    );
                    final dept = deptRaw.isNotEmpty
                        ? deptRaw[0].toUpperCase() + deptRaw.substring(1)
                        : '';
                    final avatarUrl = asString(
                      userMap['avatar_url'] ??
                          userMap['avatar'] ??
                          r['avatar_url'],
                    );
                    final initials = name
                        .trim()
                        .split(' ')
                        .where((w) => w.isNotEmpty)
                        .take(2)
                        .map((w) => w[0].toUpperCase())
                        .join();
                    final workTime = asString(
                      r['total_work_time'] ??
                          r['work_time'] ??
                          summaryMap['total_work_time'],
                    );
                    final present = asString(
                      r['present_days'] ??
                          r['present'] ??
                          summaryMap['present'] ??
                          '0',
                    );
                    final late = asString(
                      r['late_days'] ?? r['late'] ?? summaryMap['late'] ?? '0',
                    );
                    final half = asString(
                      r['half_days'] ??
                          r['half_day'] ??
                          summaryMap['half_day'] ??
                          '0',
                    );
                    final leaves = asString(
                      r['leave_days'] ??
                          r['leaves'] ??
                          summaryMap['on_leave'] ??
                          '0',
                    );
                    final holiday = asString(
                      r['holiday_days'] ??
                          r['holidays'] ??
                          summaryMap['holiday'] ??
                          '0',
                    );
                    final absent = asString(
                      r['absent_days'] ??
                          r['absent'] ??
                          summaryMap['absent'] ??
                          '0',
                    );

                    Widget pill(String label, Color color) => Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            label,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: color,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        );

                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                CircleAvatar(
                                  radius: 18,
                                  backgroundColor:
                                      AppColors.primary.withValues(alpha: 0.1),
                                  backgroundImage: avatarUrl.isNotEmpty
                                      ? CachedNetworkImageProvider(
                                          Env.resolveUrl(avatarUrl),
                                        )
                                      : null,
                                  child: avatarUrl.isNotEmpty
                                      ? null
                                      : Text(
                                          initials.isEmpty ? 'E' : initials,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.primary,
                                          ),
                                        ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        name,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 14,
                                        ),
                                      ),
                                      if (empId.isNotEmpty || dept.isNotEmpty)
                                        Text(
                                          [empId, dept]
                                              .where((s) => s.isNotEmpty)
                                              .join(' • '),
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: AppColors.textMuted,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            if (workTime.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(
                                'Total Work Time: $workTime',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                pill('P: $present', AppColors.success),
                                pill('L: $late', AppColors.warning),
                                pill('H: $half', AppColors.warning),
                                pill('LV: $leaves', AppColors.primary),
                                pill('HO: $holiday', AppColors.textSecondary),
                                pill('A: $absent', AppColors.danger),
                              ],
                            ),
                          ],
                        ),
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

class AdminLeaveBalancesScreen extends ConsumerStatefulWidget {
  const AdminLeaveBalancesScreen({super.key});

  @override
  ConsumerState<AdminLeaveBalancesScreen> createState() =>
      _AdminLeaveBalancesScreenState();
}

class _AdminLeaveBalancesScreenState
    extends ConsumerState<AdminLeaveBalancesScreen> {
  final _searchCtrl = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final asyncBalances = ref.watch(adminLeaveBalancesProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Leave Balances'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.invalidate(adminLeaveBalancesProvider),
          ),
        ],
      ),
      body: asyncBalances.when(
        loading: () => const SkeletonListView(),
        error: (e, _) => ErrorStateView(
          error: e,
          onRetry: () => ref.invalidate(adminLeaveBalancesProvider),
        ),
        data: (items) {
          if (items.isEmpty) {
            return const EmptyStateView(
              title: 'No leave balances',
              subtitle: 'Team leave balances will appear here.',
              icon: Icons.account_balance_wallet_outlined,
            );
          }
          return RefreshIndicator(
            onRefresh: () async =>
                ref.invalidate(adminLeaveBalancesProvider),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: (v) => setState(() => _searchQuery = v.trim()),
                    decoration: InputDecoration(
                      hintText: 'Search employee...',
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
                Expanded(
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, idx) {
                      final item = items[idx];
                      final userMap = asMap(item['user'] ?? item['employee']);
                      final name = asString(
                        item['name'] ??
                            item['employee_name'] ??
                            userMap['name'] ??
                            'Employee',
                      );
                      final deptRaw = asString(
                        item['department'] ?? userMap['department'],
                      );
                      if (_searchQuery.isNotEmpty) {
                        final q = _searchQuery.toLowerCase();
                        if (!name.toLowerCase().contains(q) &&
                            !deptRaw.toLowerCase().contains(q)) {
                          return const SizedBox.shrink();
                        }
                      }
                final dept = deptRaw.isNotEmpty
                    ? deptRaw[0].toUpperCase() + deptRaw.substring(1)
                    : '';
                final desigRaw = asString(
                  item['designation'] ?? userMap['designation'],
                );
                final desig = desigRaw.isEmpty
                    ? ''
                    : desigRaw
                        .split(' ')
                        .where((w) => w.isNotEmpty)
                        .map((w) => w[0].toUpperCase() + w.substring(1))
                        .join(' ');
                final subtitle = [desig, dept]
                    .where((s) => s.isNotEmpty)
                    .join(' • ');
                final avatarUrl = asString(
                  userMap['avatar_url'] ?? userMap['avatar'] ?? item['avatar'],
                );
                final balancesList = asMapList(item['balances']);
                final initials = name
                    .trim()
                    .split(' ')
                    .where((w) => w.isNotEmpty)
                    .take(2)
                    .map((w) => w[0].toUpperCase())
                    .join();
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            CircleAvatar(
                              radius: 18,
                              backgroundColor:
                                  AppColors.primary.withValues(alpha: 0.1),
                              backgroundImage: avatarUrl.isNotEmpty
                                  ? CachedNetworkImageProvider(
                                      Env.resolveUrl(avatarUrl),
                                    )
                                  : null,
                              child: avatarUrl.isNotEmpty
                                  ? null
                                  : Text(
                                      initials.isEmpty ? 'E' : initials,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.primary,
                                      ),
                                    ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    name,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14,
                                    ),
                                  ),
                                  if (subtitle.isNotEmpty)
                                    Text(
                                      subtitle,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppColors.textMuted,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        if (balancesList.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          GridView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 2,
                              crossAxisSpacing: 8,
                              mainAxisSpacing: 8,
                              childAspectRatio: 2.3,
                            ),
                            itemCount: balancesList.length,
                            itemBuilder: (_, bIdx) {
                              final b = balancesList[bIdx];
                              final lt = asMap(b['leave_type']);
                              final code = asString(
                                lt['code'] ?? lt['name'] ?? b['code'],
                                fallback: 'LEAVE',
                              );
                              final remaining = asString(
                                b['remaining_days'] ??
                                    b['remaining'] ??
                                    b['available'] ??
                                    b['balance'],
                                fallback: '0',
                              );
                              final used = asString(
                                b['used_days'] ?? b['used'] ?? b['taken'],
                                fallback: '0',
                              );
                              final allocated = asString(
                                b['allocated_days'] ?? b['allocated'],
                                fallback: '0',
                              );
                              final badgeColor = switch (code.toUpperCase()) {
                                'CL' => AppColors.primary,
                                'SL' => AppColors.warning,
                                'PL' => AppColors.success,
                                'LOP' => AppColors.danger,
                                _ => AppColors.info,
                              };
                              return Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.surfaceMuted,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color:
                                            badgeColor.withValues(alpha: 0.12),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        code,
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w800,
                                          color: badgeColor,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Text(
                                            '$remaining left',
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w800,
                                              fontFeatures: [
                                                FontFeature.tabularFigures(),
                                              ],
                                            ),
                                          ),
                                          Text(
                                            '$used used • $allocated allocated',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 10,
                                              color: AppColors.textMuted,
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
                        ],
                      ],
                    ),
                  ),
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
  }
}

