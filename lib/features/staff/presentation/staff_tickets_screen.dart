import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_response.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../data/staff_repository.dart';
import '../domain/staff_models.dart';

final staffTicketsProvider = FutureProvider<List<TicketModel>>((ref) {
  return ref.watch(staffRepositoryProvider).getTickets();
});

final staffTicketDetailProvider =
    FutureProvider.family<TicketModel, int>((ref, id) {
  return ref.watch(staffRepositoryProvider).getTicket(id);
});

Future<bool> _confirmDeleteTicket(
  BuildContext context,
  WidgetRef ref,
  int ticketId, [
  String? subject,
]) async {
  final ok = await showConfirmDialog(
    context,
    title: 'Delete Ticket?',
    message: subject != null && subject.trim().isNotEmpty
        ? 'Are you sure you want to permanently delete the ticket "$subject"? This action cannot be undone and all replies on this ticket will be removed.'
        : 'Are you sure you want to permanently delete this ticket? This action cannot be undone and all replies on this ticket will be removed.',
    cancelLabel: 'Cancel',
    confirmLabel: 'Yes, Delete',
    destructive: true,
  );
  if (!ok) return false;
  try {
    await ref.read(staffRepositoryProvider).deleteTicket(ticketId);
    ref.invalidate(staffTicketsProvider);
    if (context.mounted) {
      showAppSnackBar(context, 'Ticket deleted.');
    }
    return true;
  } on ApiException catch (e) {
    if (context.mounted) {
      showAppSnackBar(context, e.detailedMessage, isError: true);
    }
    return false;
  } catch (e) {
    if (context.mounted) {
      showAppSnackBar(context, e.toString(), isError: true);
    }
    return false;
  }
}

class StaffTicketsListScreen extends ConsumerWidget {
  const StaffTicketsListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncTickets = ref.watch(staffTicketsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Internal Tickets')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openCreateDialog(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('New Ticket'),
      ),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(staffTicketsProvider),
        child: asyncTickets.when(
          loading: () => const LoadingView(),
          error: (e, _) => ErrorStateView(
            error: e,
            onRetry: () => ref.invalidate(staffTicketsProvider),
          ),
          data: (tickets) {
            final openCount = tickets
                .where(
                  (t) =>
                      t.status.toLowerCase() == 'open' ||
                      t.status.toLowerCase() == 'pending',
                )
                .length;
            final reviewCount = tickets
                .where(
                  (t) =>
                      t.status.toLowerCase() == 'in_review' ||
                      t.status.toLowerCase() == 'in_progress',
                )
                .length;
            final resolvedCount = tickets
                .where(
                  (t) =>
                      t.status.toLowerCase() == 'resolved' ||
                      t.status.toLowerCase() == 'closed',
                )
                .length;

            return ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: tickets.isEmpty ? 2 : tickets.length + 1,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, idx) {
                if (idx == 0) {
                  return Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: AppColors.primary.withValues(alpha: 0.2),
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: const BoxDecoration(
                                color: AppColors.primary,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.verified_user_outlined,
                                color: Colors.white,
                                size: 18,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    '100% confidential, manager bypassed',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Tickets go directly to Company Administration. Your manager cannot view, track, or intercept them.',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall
                                        ?.copyWith(
                                          color: AppColors.textSecondary,
                                        ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      GridView.count(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        crossAxisCount: 2,
                        crossAxisSpacing: 10,
                        mainAxisSpacing: 10,
                        childAspectRatio: 1.65,
                        children: [
                          KpiCard(
                            label: 'MY TICKETS',
                            value: '${tickets.length}',
                          ),
                          KpiCard(
                            label: 'OPEN & PENDING',
                            value: '$openCount',
                            accentColor: AppColors.warning,
                            valueColor: AppColors.warning,
                          ),
                          KpiCard(
                            label: 'UNDER REVIEW',
                            value: '$reviewCount',
                            accentColor: AppColors.primary,
                            valueColor: AppColors.primary,
                          ),
                          KpiCard(
                            label: 'RESOLVED',
                            value: '$resolvedCount',
                            accentColor: AppColors.success,
                            valueColor: AppColors.success,
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                    ],
                  );
                }
                if (tickets.isEmpty) {
                  return const Padding(
                    padding: EdgeInsets.only(top: 24),
                    child: EmptyStateView(
                      title: 'No tickets found',
                      subtitle: 'You have not raised any tickets yet.',
                      icon: Icons.verified_user_outlined,
                    ),
                  );
                }
                final t = tickets[idx - 1];
                return Card(
                  child: ListTile(
                    onTap: () => context.push('/staff/tickets/${t.id}'),
                    title: Text(
                      t.subject,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      'Priority: ${t.priority}'
                      '${t.createdAt != null ? ' • ${formatDisplayDate(t.createdAt)}' : ''}',
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        StatusBadge(status: t.status),
                        IconButton(
                          icon: const Icon(
                            Icons.delete_outline,
                            size: 19,
                            color: AppColors.danger,
                          ),
                          tooltip: 'Delete ticket',
                          onPressed: () =>
                              _confirmDeleteTicket(context, ref, t.id, t.subject),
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
    );
  }

  Future<void> _openCreateDialog(BuildContext context, WidgetRef ref) async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => const StaffCreateTicketScreen(),
      ),
    );
    if (created == true) ref.invalidate(staffTicketsProvider);
  }
}

class StaffCreateTicketScreen extends ConsumerStatefulWidget {
  const StaffCreateTicketScreen({super.key});

  @override
  ConsumerState<StaffCreateTicketScreen> createState() =>
      _StaffCreateTicketScreenState();
}

class _StaffCreateTicketScreenState
    extends ConsumerState<StaffCreateTicketScreen> {
  final _formKey = GlobalKey<FormState>();
  final _subjectCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  String _priority = 'medium';
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _subjectCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(staffRepositoryProvider).createTicket(
            subject: _subjectCtrl.text.trim(),
            description: _descCtrl.text.trim(),
            priority: _priority,
          );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('New Support Ticket')),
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
                      controller: _subjectCtrl,
                      decoration: InputDecoration(
                        labelText: 'Subject *',
                        hintText: 'e.g. Need access to staging server',
                        hintStyle: TextStyle(
                          color: AppColors.textMuted.withValues(alpha: 0.55),
                        ),
                        floatingLabelBehavior: FloatingLabelBehavior.always,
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
                      maxLines: 4,
                      decoration: InputDecoration(
                        labelText: 'Description *',
                        hintText: 'Describe the issue or request...',
                        hintStyle: TextStyle(
                          color: AppColors.textMuted.withValues(alpha: 0.55),
                        ),
                        floatingLabelBehavior: FloatingLabelBehavior.always,
                      ),
                      validator: (v) =>
                          (v == null || v.trim().isEmpty) ? 'Required' : null,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed:
                        _saving ? null : () => Navigator.of(context).pop(false),
                    child: const Text('Cancel'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: _saving ? null : _submit,
                    child: _saving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text('Submit'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class StaffTicketDetailScreen extends ConsumerStatefulWidget {
  const StaffTicketDetailScreen({super.key, required this.ticketId});

  final int ticketId;

  @override
  ConsumerState<StaffTicketDetailScreen> createState() =>
      _StaffTicketDetailScreenState();
}

class _StaffTicketDetailScreenState
    extends ConsumerState<StaffTicketDetailScreen> {
  final _replyCtrl = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _replyCtrl.dispose();
    super.dispose();
  }

  Future<void> _sendReply() async {
    final text = _replyCtrl.text.trim();
    if (text.isEmpty) return;
    setState(() => _sending = true);
    try {
      await ref
          .read(staffRepositoryProvider)
          .replyTicket(widget.ticketId, text);
      _replyCtrl.clear();
      ref.invalidate(staffTicketDetailProvider(widget.ticketId));
    } catch (e) {
      if (mounted) showAppSnackBar(context, e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final asyncTicket = ref.watch(staffTicketDetailProvider(widget.ticketId));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Ticket Detail'),
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_outline, color: AppColors.danger),
            tooltip: 'Delete ticket',
            onPressed: () async {
              final deleted = await _confirmDeleteTicket(
                context,
                ref,
                widget.ticketId,
              );
              if (deleted && context.mounted) {
                Navigator.of(context).pop();
              }
            },
          ),
        ],
      ),
      body: asyncTicket.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorStateView(
          error: e,
          onRetry: () =>
              ref.invalidate(staffTicketDetailProvider(widget.ticketId)),
        ),
        data: (ticket) {
          final isResolved = ticket.status.toLowerCase() == 'resolved' ||
              ticket.status.toLowerCase() == 'closed';
          return Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    ticket.subject,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium
                                        ?.copyWith(fontWeight: FontWeight.w800),
                                  ),
                                ),
                                StatusBadge(status: ticket.status),
                              ],
                            ),
                            const SizedBox(height: 8),
                            InfoRow(label: 'Priority', value: ticket.priority),
                            InfoRow(
                              label: 'Created',
                              value: formatDisplayDateTime(ticket.createdAt),
                            ),
                            if (ticket.description != null) ...[
                              const Divider(height: 20),
                              Text(ticket.description!),
                            ],
                            if (!isResolved) ...[
                              const SizedBox(height: 14),
                              OutlinedButton.icon(
                                onPressed: () async {
                                  await ref
                                      .read(staffRepositoryProvider)
                                      .resolveTicket(widget.ticketId);
                                  ref.invalidate(
                                    staffTicketDetailProvider(widget.ticketId),
                                  );
                                  ref.invalidate(staffTicketsProvider);
                                },
                                icon: const Icon(Icons.check_circle_outline),
                                label: const Text('Mark Resolved'),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    const SectionHeader(title: 'Replies'),
                    const SizedBox(height: 8),
                    if (ticket.replies.isEmpty)
                      const Text(
                        'No replies yet.',
                        style: TextStyle(color: AppColors.textMuted),
                      )
                    else
                      ...ticket.replies.map(
                        (r) => Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Card(
                            child: ListTile(
                              title: Text(
                                r.authorName ?? 'Team',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                              subtitle: Text(
                                '${r.message}\n${formatDisplayDateTime(r.createdAt)}',
                              ),
                              isThreeLine: true,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _replyCtrl,
                          decoration: const InputDecoration(
                            hintText: 'Write a reply...',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        onPressed: _sending ? null : _sendReply,
                        icon: _sending
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.send),
                      ),
                    ],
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

