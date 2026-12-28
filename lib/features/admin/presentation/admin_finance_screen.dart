import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../core/widgets/file_helpers.dart';
import '../../staff/domain/staff_models.dart';
import '../data/admin_repository.dart';
import 'admin_recurring_invoices_screen.dart';
import '../domain/admin_models.dart';

final adminInvoicesProvider = FutureProvider<List<InvoiceModel>>((ref) {
  return ref.watch(adminRepositoryProvider).getInvoices();
});

final adminInvoiceDetailProvider =
    FutureProvider.family<InvoiceModel, int>((ref, id) {
  return ref.watch(adminRepositoryProvider).getInvoice(id);
});

final adminExpensesProvider =
    FutureProvider.family<List<ExpenseModel>, bool>((ref, pendingOnly) {
  return ref.watch(adminRepositoryProvider).getExpenses(pendingOnly: pendingOnly);
});

class AdminFinanceScreen extends ConsumerWidget {
  const AdminFinanceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          toolbarHeight: 0,
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Invoices'),
              Tab(text: 'Expenses'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            _AdminInvoicesTab(),
            _AdminExpensesTab(),
          ],
        ),
      ),
    );
  }
}

class _AdminInvoicesTab extends ConsumerStatefulWidget {
  const _AdminInvoicesTab();

  @override
  ConsumerState<_AdminInvoicesTab> createState() => _AdminInvoicesTabState();
}

class _AdminInvoicesTabState extends ConsumerState<_AdminInvoicesTab> {
  final _searchCtrl = TextEditingController();
  String _query = '';
  String _statusFilter = 'all';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final asyncInvoices = ref.watch(adminInvoicesProvider);
    const statuses = [
      ('all', 'All'),
      ('draft', 'Draft'),
      ('sent', 'Sent'),
      ('partial', 'Partial'),
      ('paid', 'Paid'),
      ('overdue', 'Overdue'),
    ];

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openCreateInvoice(context, ref),
        icon: const Icon(Icons.receipt),
        label: const Text('New Invoice'),
      ),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(adminInvoicesProvider),
        child: asyncInvoices.when(
          loading: () => const LoadingView(),
          error: (e, _) => ErrorStateView(
            error: e,
            onRetry: () => ref.invalidate(adminInvoicesProvider),
          ),
          data: (invoices) {
            final filtered = invoices.where((inv) {
              if (_statusFilter != 'all' &&
                  inv.status.toLowerCase() != _statusFilter) {
                return false;
              }
              if (_query.isNotEmpty) {
                final q = _query.toLowerCase();
                final matchNum = inv.invoiceNumber.toLowerCase().contains(q);
                final matchClient =
                    (inv.customerName ?? '').toLowerCase().contains(q);
                if (!matchNum && !matchClient) return false;
              }
              return true;
            }).toList();

            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  child: Row(
                    children: [
                      ActionChip(
                        avatar: const Icon(Icons.repeat_outlined, size: 16),
                        label: const Text('Recurring Invoices'),
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                const AdminRecurringInvoicesScreen(),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: (v) => setState(() => _query = v.trim()),
                    decoration: const InputDecoration(
                      hintText: 'Search invoices by number or client...',
                      prefixIcon: Icon(Icons.search, size: 18),
                      isDense: true,
                    ),
                  ),
                ),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(16, 2, 16, 6),
                  child: Row(
                    children: statuses.map((s) {
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(s.$2),
                          selected: _statusFilter == s.$1,
                          onSelected: (_) =>
                              setState(() => _statusFilter = s.$1),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                Expanded(
                  child: filtered.isEmpty
                      ? const EmptyStateView(
                          title: 'No matching invoices',
                          icon: Icons.request_quote_outlined,
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                          itemCount: filtered.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, idx) {
                final inv = filtered[idx];
                return Card(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => context.push('/admin/invoices/${inv.id}'),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  inv.invoiceNumber,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  [
                                    inv.customerName ?? 'Client',
                                    if (inv.dueDate != null)
                                      'Due ${formatDisplayDate(inv.dueDate)}',
                                  ].join(' • '),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                formatCurrency(inv.totalAmount),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 6),
                              StatusBadge(status: inv.status),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _openCreateInvoice(BuildContext context, WidgetRef ref) async {
    final lookups = ref.read(adminLookupsProvider).asData?.value;
    final customers = lookups?.customers ?? const [];
    if (customers.isEmpty) {
      showAppSnackBar(
        context,
        'Create a customer first before issuing an invoice.',
        isError: true,
      );
      return;
    }

    final formKey = GlobalKey<FormState>();
    int customerId = customers.first.id;
    final amountCtrl = TextEditingController();
    final notesCtrl = TextEditingController();

    final created = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Create Invoice'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<int>(
                initialValue: customerId,
                decoration: const InputDecoration(labelText: 'Customer'),
                items: customers
                    .map(
                      (c) => DropdownMenuItem(value: c.id, child: Text(c.name)),
                    )
                    .toList(),
                onChanged: (v) => customerId = v ?? customerId,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: amountCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Total Amount'),
                validator: (v) => (double.tryParse(v ?? '') ?? 0) <= 0
                    ? 'Enter a valid amount'
                    : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: notesCtrl,
                decoration: const InputDecoration(labelText: 'Notes'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              if (!formKey.currentState!.validate()) return;
              await ref.read(adminRepositoryProvider).createInvoice(
                    customerId: customerId,
                    total: double.parse(amountCtrl.text.trim()),
                    notes: notesCtrl.text.trim(),
                  );
              if (ctx.mounted) Navigator.of(ctx).pop(true);
            },
            child: const Text('Create'),
          ),
        ],
      ),
    );
    if (created == true) ref.invalidate(adminInvoicesProvider);
  }
}

class _AdminExpensesTab extends ConsumerStatefulWidget {
  const _AdminExpensesTab();

  @override
  ConsumerState<_AdminExpensesTab> createState() => _AdminExpensesTabState();
}

class _AdminExpensesTabState extends ConsumerState<_AdminExpensesTab> {
  bool _pendingOnly = true;

  @override
  Widget build(BuildContext context) {
    final asyncExpenses = ref.watch(adminExpensesProvider(_pendingOnly));

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Row(
            children: [
              ChoiceChip(
                label: const Text('Pending Approval'),
                selected: _pendingOnly,
                onSelected: (_) => setState(() => _pendingOnly = true),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: const Text('All Expenses'),
                selected: !_pendingOnly,
                onSelected: (_) => setState(() => _pendingOnly = false),
              ),
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () async =>
                ref.invalidate(adminExpensesProvider(_pendingOnly)),
            child: asyncExpenses.when(
              loading: () => const LoadingView(),
              error: (e, _) => ErrorStateView(
                error: e,
                onRetry: () =>
                    ref.invalidate(adminExpensesProvider(_pendingOnly)),
              ),
              data: (expenses) {
                if (expenses.isEmpty) {
                  return const EmptyStateView(
                    title: 'No expenses found',
                    icon: Icons.receipt_long_outlined,
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: expenses.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, idx) {
                    final e = expenses[idx];
                    final isPending = e.status.toLowerCase() == 'pending';
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    e.title,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                StatusBadge(status: e.status),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${e.staffName ?? 'Staff'} • ${formatCurrency(e.amount)} • ${formatDisplayDate(e.expenseDate)}',
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 13,
                              ),
                            ),
                            if (isPending) ...[
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton(
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: AppColors.danger,
                                      ),
                                      onPressed: () async {
                                        await ref
                                            .read(adminRepositoryProvider)
                                            .decideExpense(
                                              e.id,
                                              decision: 'rejected',
                                            );
                                        ref.invalidate(adminExpensesProvider);
                                      },
                                      child: const Text('Reject'),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: FilledButton(
                                      style: FilledButton.styleFrom(
                                        minimumSize: const Size(0, 42),
                                      ),
                                      onPressed: () async {
                                        await ref
                                            .read(adminRepositoryProvider)
                                            .decideExpense(
                                              e.id,
                                              decision: 'approved',
                                            );
                                        ref.invalidate(adminExpensesProvider);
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
          ),
        ),
      ],
    );
  }
}

class AdminInvoiceDetailScreen extends ConsumerWidget {
  const AdminInvoiceDetailScreen({super.key, required this.invoiceId});

  final int invoiceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncInvoice = ref.watch(adminInvoiceDetailProvider(invoiceId));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Invoice Detail'),
        actions: [
          IconButton(
            tooltip: 'Send on WhatsApp',
            icon: const Icon(Icons.chat_outlined),
            onPressed: () =>
                showSendInvoiceWhatsappSheet(context, ref, invoiceId),
          ),
          IconButton(
            tooltip: 'Share PDF',
            icon: const Icon(Icons.picture_as_pdf_outlined),
            onPressed: () => FileHelpers.downloadAndShare(
              context,
              apiClient: ref.read(apiClientProvider),
              endpoint: ApiEndpoints.adminInvoicePdf(invoiceId),
              fileName: 'invoice_$invoiceId.pdf',
            ),
          ),
        ],
      ),
      body: asyncInvoice.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorStateView(
          error: e,
          onRetry: () => ref.invalidate(adminInvoiceDetailProvider(invoiceId)),
        ),
        data: (inv) => ListView(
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
                            inv.invoiceNumber,
                            style: Theme.of(context)
                                .textTheme
                                .titleLarge
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                        ),
                        StatusBadge(status: inv.status),
                      ],
                    ),
                    const SizedBox(height: 10),
                    InfoRow(
                      label: 'Customer',
                      value: inv.customerName ?? '—',
                    ),
                    InfoRow(
                      label: 'Total',
                      value: formatCurrency(inv.totalAmount),
                    ),
                    InfoRow(
                      label: 'Paid',
                      value: formatCurrency(inv.paidAmount),
                    ),
                    InfoRow(
                      label: 'Due',
                      value: formatCurrency(inv.dueAmount),
                    ),
                    InfoRow(
                      label: 'Due Date',
                      value: formatDisplayDate(inv.dueDate),
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 42),
                          ),
                          onPressed: () async {
                            await ref
                                .read(adminRepositoryProvider)
                                .sendInvoice(invoiceId);
                            ref.invalidate(
                              adminInvoiceDetailProvider(invoiceId),
                            );
                            ref.invalidate(adminInvoicesProvider);
                            if (context.mounted) {
                              showAppSnackBar(context, 'Invoice sent.');
                            }
                          },
                          icon: const Icon(Icons.send, size: 18),
                          label: const Text('Send'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () =>
                              _recordPayment(context, ref, inv.dueAmount),
                          icon: const Icon(Icons.payments_outlined, size: 18),
                          label: const Text('Record Payment'),
                        ),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.danger,
                          ),
                          onPressed: () async {
                            final ok = await showConfirmDialog(
                              context,
                              title: 'Cancel Invoice',
                              message: 'Cancel ${inv.invoiceNumber}?',
                              confirmLabel: 'Cancel Invoice',
                              destructive: true,
                            );
                            if (!ok) return;
                            await ref
                                .read(adminRepositoryProvider)
                                .cancelInvoice(invoiceId);
                            ref.invalidate(
                              adminInvoiceDetailProvider(invoiceId),
                            );
                            ref.invalidate(adminInvoicesProvider);
                          },
                          icon: const Icon(Icons.cancel_outlined, size: 18),
                          label: const Text('Cancel'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            const SectionHeader(title: 'Payment History'),
            const SizedBox(height: 8),
            if (inv.payments.isEmpty)
              const Text(
                'No payments recorded yet.',
                style: TextStyle(color: AppColors.textMuted),
              )
            else
              ...inv.payments.map(
                (p) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Card(
                    child: ListTile(
                      title: Text(
                        formatCurrency(p.amount),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        '${p.method ?? 'Payment'} • ${formatDisplayDate(p.paymentDate)}',
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _recordPayment(
    BuildContext context,
    WidgetRef ref,
    double due,
  ) async {
    final amountCtrl = TextEditingController(
      text: due > 0 ? due.toStringAsFixed(2) : '',
    );
    final refCtrl = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Record Payment'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: amountCtrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Amount'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: refCtrl,
              decoration: const InputDecoration(labelText: 'Reference'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              final amt = double.tryParse(amountCtrl.text.trim()) ?? 0;
              if (amt <= 0) return;
              await ref.read(adminRepositoryProvider).recordInvoicePayment(
                    invoiceId,
                    amount: amt,
                    reference: refCtrl.text.trim(),
                  );
              if (ctx.mounted) Navigator.of(ctx).pop(true);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (saved == true) {
      ref.invalidate(adminInvoiceDetailProvider(invoiceId));
      ref.invalidate(adminInvoicesProvider);
    }
  }
}

