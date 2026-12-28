import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../data/staff_repository.dart';
import '../domain/staff_models.dart';
import 'staff_dashboard_screen.dart';

final staffAttendanceHistoryProvider = FutureProvider.family<
    List<AttendanceRecord>, ({int year, int month})>((ref, params) {
  return ref.watch(staffRepositoryProvider).getAttendanceHistory(
        year: params.year,
        month: params.month,
      );
});

class StaffAttendanceScreen extends ConsumerStatefulWidget {
  const StaffAttendanceScreen({super.key});

  @override
  ConsumerState<StaffAttendanceScreen> createState() =>
      _StaffAttendanceScreenState();
}

class _StaffAttendanceScreenState extends ConsumerState<StaffAttendanceScreen> {
  DateTime _selectedMonth = DateTime(DateTime.now().year, DateTime.now().month);
  final _notesCtrl = TextEditingController();
  bool _busy = false;
  Timer? _clockTimer;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _punch(bool punchOut) async {
    setState(() => _busy = true);
    try {
      final repo = ref.read(staffRepositoryProvider);
      if (punchOut) {
        await repo.punchOut(notes: _notesCtrl.text.trim());
      } else {
        await repo.punchIn(notes: _notesCtrl.text.trim());
      }
      _notesCtrl.clear();
      ref.invalidate(staffAttendanceStatusProvider);
      ref.invalidate(
        staffAttendanceHistoryProvider(
          (year: _selectedMonth.year, month: _selectedMonth.month),
        ),
      );
      if (mounted) {
        showAppSnackBar(
          context,
          punchOut ? 'Punched out for today.' : 'Punched in for today.',
        );
      }
    } catch (e) {
      if (mounted) showAppSnackBar(context, e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  DateTime? _parsePunchInTime(String? raw, DateTime now) {
    if (raw == null || raw.trim().isEmpty) return null;
    final trimmed = raw.trim();
    final iso = DateTime.tryParse(trimmed);
    if (iso != null) return iso.toLocal();

    for (final pattern in const [
      'hh:mm a',
      'h:mm a',
      'hh:mm:ss a',
      'h:mm:ss a',
      'HH:mm:ss',
      'HH:mm',
    ]) {
      try {
        final parsed = DateFormat(pattern).parseStrict(trimmed);
        return DateTime(
          now.year,
          now.month,
          now.day,
          parsed.hour,
          parsed.minute,
          parsed.second,
        );
      } catch (_) {
        // Try next format.
      }
    }
    return null;
  }

  void _changeMonth(int delta) {
    setState(() {
      _selectedMonth = DateTime(
        _selectedMonth.year,
        _selectedMonth.month + delta,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final asyncStatus = ref.watch(staffAttendanceStatusProvider);
    final historyKey = (
      year: _selectedMonth.year,
      month: _selectedMonth.month,
    );
    final asyncHistory = ref.watch(staffAttendanceHistoryProvider(historyKey));

    return Scaffold(
      appBar: AppBar(title: const Text('Attendance')),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(staffAttendanceStatusProvider);
          ref.invalidate(staffAttendanceHistoryProvider(historyKey));
        },
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: asyncStatus.when(
                  loading: () => const LoadingView(),
                  error: (e, _) => ErrorStateView(
                    error: e,
                    onRetry: () =>
                        ref.invalidate(staffAttendanceStatusProvider),
                  ),
                  data: (status) {
                    final active = status.isPunchedIn && !status.isPunchedOut;
                    final start = _parsePunchInTime(status.punchInAt, _now);
                    final rawElapsed = (active && start != null)
                        ? _now.difference(start)
                        : Duration(minutes: status.workedMinutes);
                    final elapsed =
                        rawElapsed.isNegative ? Duration.zero : rawElapsed;

                    final hh = elapsed.inHours.toString().padLeft(2, '0');
                    final mm =
                        (elapsed.inMinutes % 60).toString().padLeft(2, '0');
                    final ss =
                        (elapsed.inSeconds % 60).toString().padLeft(2, '0');

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              DateFormat('EEEE, dd MMM yyyy').format(_now),
                              style: Theme.of(context)
                                  .textTheme
                                  .titleSmall
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            StatusBadge(
                              status: active
                                  ? 'Checked In'
                                  : status.isPunchedOut
                                      ? 'Completed'
                                      : 'Not Checked In',
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 24,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: active
                                  ? AppColors.primary.withValues(alpha: 0.08)
                                  : AppColors.surfaceMuted,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Text(
                              '$hh:$mm:$ss',
                              style: Theme.of(context)
                                  .textTheme
                                  .headlineMedium
                                  ?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.primaryDark,
                                    letterSpacing: 1.2,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Center(
                          child: Text(
                            status.punchInAt != null
                                ? 'Punch In: ${formatDisplayDateTime(status.punchInAt)}'
                                : 'No punch-in recorded yet today',
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(color: AppColors.textMuted),
                          ),
                        ),
                        const SizedBox(height: 14),
                        if (!status.isPunchedOut) ...[
                          TextField(
                            controller: _notesCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Shift notes (optional)',
                            ),
                          ),
                          const SizedBox(height: 12),
                          FilledButton.icon(
                            style: active
                                ? FilledButton.styleFrom(
                                    backgroundColor: AppColors.danger,
                                  )
                                : null,
                            onPressed: _busy ? null : () => _punch(active),
                            icon: Icon(
                              active ? Icons.logout : Icons.login,
                            ),
                            label: Text(active ? 'Punch Out' : 'Punch In'),
                          ),
                        ],
                      ],
                    );
                  },
                ),
              ),
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Monthly History',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                Row(
                  children: [
                    IconButton(
                      onPressed: () => _changeMonth(-1),
                      icon: const Icon(Icons.chevron_left),
                    ),
                    Text(
                      DateFormat('MMM yyyy').format(_selectedMonth),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    IconButton(
                      onPressed: () => _changeMonth(1),
                      icon: const Icon(Icons.chevron_right),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 8),
            asyncHistory.when(
              loading: () => const LoadingView(),
              error: (e, _) => ErrorStateView(
                error: e,
                onRetry: () =>
                    ref.invalidate(staffAttendanceHistoryProvider(historyKey)),
              ),
              data: (records) {
                if (records.isEmpty) {
                  return const EmptyStateView(
                    title: 'No attendance records',
                    subtitle: 'No logs found for the selected month.',
                    icon: Icons.calendar_today_outlined,
                  );
                }
                return Column(
                  children: records
                      .map(
                        (r) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Card(
                            child: ListTile(
                              title: Text(
                                formatDisplayDate(r.date),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              subtitle: Text(
                                'In: ${formatDisplayDateTime(r.punchInAt)}\nOut: ${formatDisplayDateTime(r.punchOutAt)}',
                              ),
                              isThreeLine: true,
                              trailing: StatusBadge(status: r.status),
                            ),
                          ),
                        ),
                      )
                      .toList(),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

