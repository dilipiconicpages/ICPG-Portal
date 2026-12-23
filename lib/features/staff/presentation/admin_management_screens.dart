import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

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
                          final name = asString(
                            r['name'] ??
                                r['employee_name'] ??
                                r['user_name'] ??
                                'Employee',
                          );
                          final empId = asString(
                            r['employee_code'] ?? r['emp_id'] ?? r['code'],
                          );
                          final dept = asString(r['department']);
                          final status = asString(
                            r['status'],
                            fallback: 'Unmarked',
                          );
                          final checkIn = asString(
                            r['check_in'] ?? r['punch_in'],
                            fallback: '—',
                          );
                          final checkOut = asString(
                            r['check_out'] ?? r['punch_out'],
                            fallback: '—',
                          );
                          final hours = asString(
                            r['hours'] ?? r['worked_hours'],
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
                    final name = asString(
                      r['name'] ?? r['employee_name'] ?? 'Employee',
                    );
                    final present = asString(r['present_days'] ?? r['present'], fallback: '0');
                    final absent = asString(r['absent_days'] ?? r['absent'], fallback: '0');
                    final leaves = asString(r['leave_days'] ?? r['leaves'], fallback: '0');
                    return Card(
                      child: ListTile(
                        title: Text(
                          name,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          'Present: $present  •  Absent: $absent  •  Leaves: $leaves',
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

class AdminLeaveBalancesScreen extends ConsumerWidget {
  const AdminLeaveBalancesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
            child: ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, idx) {
                final item = items[idx];
                final name = asString(
                  item['name'] ?? item['employee_name'] ?? 'Employee',
                );
                final dept = asString(item['department']);
                final remaining = asString(
                  item['remaining'] ?? item['balance'] ?? item['available'],
                  fallback: '—',
                );
                final used = asString(item['used'] ?? item['taken'], fallback: '0');
                return Card(
                  child: ListTile(
                    title: Text(
                      name,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: dept.isNotEmpty ? Text(dept) : null,
                    trailing: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '$remaining left',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                          ),
                        ),
                        Text(
                          '$used used',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}

