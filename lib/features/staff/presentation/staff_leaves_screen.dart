import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/config/env.dart';

import '../../../core/network/api_response.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../auth/presentation/auth_provider.dart';
import '../data/staff_repository.dart';
import '../domain/staff_models.dart';

final staffLeavesProvider = FutureProvider<StaffLeavesBundle>((ref) {
  return ref.watch(staffRepositoryProvider).getLeaves();
});

final staffLeaveApprovalsProvider = FutureProvider<List<LeaveModel>>((ref) {
  return ref.watch(staffRepositoryProvider).getLeaveApprovals();
});

class StaffLeavesScreen extends ConsumerWidget {
  const StaffLeavesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).user;
    final canViewApprovals = user != null &&
        (user.can('leaves.view') ||
            user.can('leaves.approve') ||
            user.isManager ||
            user.isHr);

    return DefaultTabController(
      length: canViewApprovals ? 2 : 1,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Leaves'),
          bottom: canViewApprovals
              ? const TabBar(
                  tabs: [
                    Tab(text: 'My Leaves'),
                    Tab(text: 'Approvals'),
                  ],
                )
              : null,
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => _openApplyLeaveSheet(context, ref),
          icon: const Icon(Icons.add),
          label: const Text('Apply Leave'),
        ),
        body: TabBarView(
          children: [
            const _MyLeavesTab(),
            if (canViewApprovals) const _LeaveApprovalsTab(),
          ],
        ),
      ),
    );
  }

  Future<void> _openApplyLeaveSheet(BuildContext context, WidgetRef ref) async {
    final bundle = ref.read(staffLeavesProvider).asData?.value;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _ApplyLeaveSheet(
        leaveTypes: bundle?.leaveTypes ?? const [],
        onSubmitted: () {
          ref.invalidate(staffLeavesProvider);
          ref.invalidate(staffLeaveApprovalsProvider);
        },
      ),
    );
  }
}

class StaffLeaveApprovalsScreen extends ConsumerStatefulWidget {
  const StaffLeaveApprovalsScreen({super.key});

  @override
  ConsumerState<StaffLeaveApprovalsScreen> createState() =>
      _StaffLeaveApprovalsScreenState();
}

class _StaffLeaveApprovalsScreenState
    extends ConsumerState<StaffLeaveApprovalsScreen> {
  String _search = '';
  String _statusFilter = 'pending';
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final asyncApprovals = ref.watch(staffLeaveApprovalsProvider);
    final allLeaves = asyncApprovals.asData?.value ?? const <LeaveModel>[];
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final pendingCount =
        allLeaves.where((l) => l.status.toLowerCase() == 'pending').length;
    final approvedThisMonth = allLeaves.where((l) {
      if (l.status.toLowerCase() != 'approved') return false;
      final dt = DateTime.tryParse(l.startDate)?.toLocal();
      return dt != null && dt.year == now.year && dt.month == now.month;
    }).length;
    final onLeaveToday = allLeaves.where((l) {
      if (l.status.toLowerCase() != 'approved') return false;
      final start = DateTime.tryParse(l.startDate)?.toLocal();
      final end = DateTime.tryParse(l.endDate)?.toLocal();
      if (start == null || end == null) return false;
      final s = DateTime(start.year, start.month, start.day);
      final e = DateTime(end.year, end.month, end.day);
      return !today.isBefore(s) && !today.isAfter(e);
    }).length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Leave Requests'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.invalidate(staffLeaveApprovalsProvider),
          ),
        ],
      ),
      body: Column(
        children: [
          SizedBox(
            height: 76,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              scrollDirection: Axis.horizontal,
              children: [
                _LeaveStatCard(label: 'PENDING', value: '$pendingCount'),
                const SizedBox(width: 10),
                _LeaveStatCard(
                  label: 'APPROVED THIS MONTH',
                  value: '$approvedThisMonth',
                ),
                const SizedBox(width: 10),
                _LeaveStatCard(label: 'ON LEAVE TODAY', value: '$onLeaveToday'),
                const SizedBox(width: 10),
                _LeaveStatCard(
                  label: 'TOTAL',
                  value: '${allLeaves.length}',
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: TextField(
              controller: _searchCtrl,
              decoration: InputDecoration(
                hintText: 'Search employee or reason...',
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
              onChanged: (v) => setState(() => _search = v.trim().toLowerCase()),
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              scrollDirection: Axis.horizontal,
              children: [
                for (final item in const [
                  ('pending', 'Pending'),
                  ('approved', 'Approved'),
                  ('rejected', 'Rejected'),
                  ('all', 'All'),
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(item.$2),
                      selected: _statusFilter == item.$1,
                      onSelected: (_) =>
                          setState(() => _statusFilter = item.$1),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: _LeaveApprovalsTab(
              searchQuery: _search,
              statusFilter: _statusFilter,
            ),
          ),
        ],
      ),
    );
  }
}

class _LeaveStatCard extends StatelessWidget {
  const _LeaveStatCard({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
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
            value,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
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
  }
}

class _MyLeavesTab extends ConsumerWidget {
  const _MyLeavesTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncLeaves = ref.watch(staffLeavesProvider);

    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(staffLeavesProvider),
      child: asyncLeaves.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorStateView(
          error: e,
          onRetry: () => ref.invalidate(staffLeavesProvider),
        ),
        data: (bundle) {
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (bundle.balances.isNotEmpty) ...[
                const SectionHeader(title: 'Leave Balances'),
                const SizedBox(height: 8),
                SizedBox(
                  height: 112,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: bundle.balances.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 10),
                    itemBuilder: (context, idx) {
                      final b = bundle.balances[idx];
                      return SizedBox(
                        width: 145,
                        child: KpiCard(
                          label: b.name,
                          value: '${b.balance ?? 0}',
                          subtitle: 'Available days',
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 18),
              ],
              const SectionHeader(title: 'Leave History'),
              const SizedBox(height: 8),
              if (bundle.leaves.isEmpty)
                const EmptyStateView(
                  title: 'No leave requests yet',
                  subtitle: 'Tap "Apply Leave" to submit a request.',
                  icon: Icons.event_busy_outlined,
                )
              else
                ...bundle.leaves.map(
                  (leave) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Card(
                      child: ListTile(
                        title: Text(
                          leave.typeName,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          '${formatDisplayDate(leave.startDate)} → ${formatDisplayDate(leave.endDate)}'
                          '${leave.isHalfDay ? ' (Half Day)' : ''}'
                          '${leave.reason != null ? '\n${leave.reason}' : ''}',
                        ),
                        isThreeLine: leave.reason != null,
                        trailing: StatusBadge(status: leave.status),
                      ),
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

class _LeaveApprovalsTab extends ConsumerWidget {
  const _LeaveApprovalsTab({
    this.searchQuery = '',
    this.statusFilter = 'all',
  });

  final String searchQuery;
  final String statusFilter;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).user;
    final canApprove =
        user != null && (user.can('leaves.approve') || user.isManager);
    final asyncApprovals = ref.watch(staffLeaveApprovalsProvider);

    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(staffLeaveApprovalsProvider),
      child: asyncApprovals.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorStateView(
          error: e,
          onRetry: () => ref.invalidate(staffLeaveApprovalsProvider),
        ),
        data: (rawItems) {
          final items = rawItems.where((l) {
            if (statusFilter != 'all' &&
                l.status.toLowerCase() != statusFilter) {
              return false;
            }
            if (searchQuery.isNotEmpty) {
              final hay =
                  '${l.employeeName ?? ''} ${l.typeName} ${l.reason ?? ''}'
                      .toLowerCase();
              if (!hay.contains(searchQuery)) return false;
            }
            return true;
          }).toList();
          if (items.isEmpty) {
            return const EmptyStateView(
              title: 'No leave requests',
              subtitle: 'Requests appear here as employees apply.',
              icon: Icons.check_circle_outline,
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final leave = items[index];
              final isPending = leave.status.toLowerCase() == 'pending';

              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Builder(
                            builder: (_) {
                              final name = leave.employeeName ?? 'Team Member';
                              final initials = name
                                  .trim()
                                  .split(' ')
                                  .where((w) => w.isNotEmpty)
                                  .take(2)
                                  .map((w) => w[0].toUpperCase())
                                  .join();
                              return CircleAvatar(
                                radius: 15,
                                backgroundColor:
                                    AppColors.primary.withValues(alpha: 0.12),
                                backgroundImage: (leave.employeeAvatar != null &&
                                        leave.employeeAvatar!.isNotEmpty)
                                    ? CachedNetworkImageProvider(
                                        Env.resolveUrl(leave.employeeAvatar),
                                      )
                                    : null,
                                child: (leave.employeeAvatar != null &&
                                        leave.employeeAvatar!.isNotEmpty)
                                    ? null
                                    : Text(
                                        initials.isEmpty ? 'U' : initials,
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.primary,
                                        ),
                                      ),
                              );
                            },
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              leave.employeeName ?? 'Team Member',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                              ),
                            ),
                          ),
                          StatusBadge(status: leave.status),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${leave.typeName} • ${formatDisplayDate(leave.startDate)} → ${formatDisplayDate(leave.endDate)}'
                        '${leave.isHalfDay ? ' (Half day)' : ''}',
                        style: const TextStyle(color: AppColors.textSecondary),
                      ),
                      if (leave.reason != null) ...[
                        const SizedBox(height: 4),
                        Text(leave.reason!),
                      ],
                      if (canApprove && isPending) ...[
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: AppColors.danger,
                                ),
                                onPressed: () async {
                                  try {
                                    await ref
                                        .read(staffRepositoryProvider)
                                        .rejectLeave(leave.id);
                                    ref.invalidate(staffLeaveApprovalsProvider);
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
                                child: const Text('Reject'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: FilledButton(
                                style: FilledButton.styleFrom(
                                  minimumSize: const Size(0, 44),
                                ),
                                onPressed: () async {
                                  try {
                                    await ref
                                        .read(staffRepositoryProvider)
                                        .approveLeave(leave.id);
                                    ref.invalidate(staffLeaveApprovalsProvider);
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
                                child: const Text('Approve'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _ApplyLeaveSheet extends ConsumerStatefulWidget {
  const _ApplyLeaveSheet({
    required this.leaveTypes,
    required this.onSubmitted,
  });

  final List<LeaveTypeModel> leaveTypes;
  final VoidCallback onSubmitted;

  @override
  ConsumerState<_ApplyLeaveSheet> createState() => _ApplyLeaveSheetState();
}

class _ApplyLeaveSheetState extends ConsumerState<_ApplyLeaveSheet> {
  final _formKey = GlobalKey<FormState>();
  final _reasonCtrl = TextEditingController();

  int? _leaveTypeId;
  DateTime _startDate = DateTime.now();
  DateTime _endDate = DateTime.now();
  bool _isHalfDay = false;
  String _halfDaySession = 'first_half';
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _leaveTypeId = widget.leaveTypes.firstOrNull?.id;
  }

  @override
  void dispose() {
    _reasonCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate(bool isStart) async {
    final initial = isStart ? _startDate : _endDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2024),
      lastDate: DateTime(2030),
    );
    if (picked == null) return;
    setState(() {
      if (isStart) {
        _startDate = picked;
        if (_endDate.isBefore(_startDate) || _isHalfDay) {
          _endDate = picked;
        }
      } else {
        _endDate = picked;
      }
    });
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    final fmt = DateFormat('yyyy-MM-dd');
    try {
      await ref.read(staffRepositoryProvider).applyLeave(
            leaveTypeId: _leaveTypeId,
            startDate: fmt.format(_startDate),
            endDate: fmt.format(_isHalfDay ? _startDate : _endDate),
            isHalfDay: _isHalfDay,
            halfDaySession: _isHalfDay ? _halfDaySession : null,
            reason: _reasonCtrl.text.trim(),
          );
      if (mounted) {
        Navigator.of(context).pop();
        widget.onSubmitted();
        showAppSnackBar(context, 'Leave request submitted.');
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.detailedMessage);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final fmt = DateFormat('dd MMM yy');
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Apply for Leave',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 12),
              FormErrorBanner(message: _error),
              if (widget.leaveTypes.isNotEmpty) ...[
                DropdownButtonFormField<int>(
                  initialValue: _leaveTypeId,
                  decoration: const InputDecoration(labelText: 'Leave Type'),
                  items: widget.leaveTypes
                      .map(
                        (t) => DropdownMenuItem(
                          value: t.id,
                          child: Text(t.name),
                        ),
                      )
                      .toList(),
                  onChanged: (v) => setState(() => _leaveTypeId = v),
                ),
                const SizedBox(height: 12),
              ],
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Half Day Leave'),
                value: _isHalfDay,
                onChanged: (v) => setState(() {
                  _isHalfDay = v;
                  if (v) _endDate = _startDate;
                }),
              ),
              if (_isHalfDay) ...[
                DropdownButtonFormField<String>(
                  initialValue: _halfDaySession,
                  decoration: const InputDecoration(labelText: 'Session'),
                  items: const [
                    DropdownMenuItem(
                      value: 'first_half',
                      child: Text('First Half (Morning)'),
                    ),
                    DropdownMenuItem(
                      value: 'second_half',
                      child: Text('Second Half (Afternoon)'),
                    ),
                  ],
                  onChanged: (v) =>
                      setState(() => _halfDaySession = v ?? 'first_half'),
                ),
                const SizedBox(height: 12),
              ],
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _pickDate(true),
                      icon: const Icon(Icons.date_range, size: 18),
                      label: Text(
                        'From: ${fmt.format(_startDate)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  if (!_isHalfDay) ...[
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _pickDate(false),
                        icon: const Icon(Icons.date_range, size: 18),
                        label: Text(
                          'To: ${fmt.format(_endDate)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _reasonCtrl,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Reason'),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Reason required' : null,
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _submitting ? null : _submit,
                child: _submitting
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text('Submit Leave Request'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

