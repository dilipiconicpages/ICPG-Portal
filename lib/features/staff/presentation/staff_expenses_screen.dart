import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/network/api_response.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../core/widgets/file_helpers.dart';
import '../data/staff_repository.dart';
import '../domain/staff_models.dart';

final staffExpensesProvider = FutureProvider<List<ExpenseModel>>((ref) {
  return ref.watch(staffRepositoryProvider).getExpenses();
});

class StaffExpensesScreen extends ConsumerWidget {
  const StaffExpensesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncExpenses = ref.watch(staffExpensesProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('My Expenses')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openCreateSheet(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Add Expense'),
      ),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(staffExpensesProvider),
        child: asyncExpenses.when(
          loading: () => const LoadingView(),
          error: (e, _) => ErrorStateView(
            error: e,
            onRetry: () => ref.invalidate(staffExpensesProvider),
          ),
          data: (expenses) {
            final totalClaimed =
                expenses.fold<double>(0, (s, e) => s + e.amount);
            final pendingList = expenses
                .where((e) => e.status.toLowerCase() == 'pending')
                .toList();
            final approvedList = expenses
                .where((e) => e.status.toLowerCase() == 'approved')
                .toList();
            final rejectedList = expenses
                .where((e) => e.status.toLowerCase() == 'rejected')
                .toList();
            final pendingSum =
                pendingList.fold<double>(0, (s, e) => s + e.amount);
            final approvedSum =
                approvedList.fold<double>(0, (s, e) => s + e.amount);
            final rejectedSum =
                rejectedList.fold<double>(0, (s, e) => s + e.amount);

            return ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: expenses.isEmpty ? 2 : expenses.length + 1,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, idx) {
                if (idx == 0) {
                  return Column(
                    children: [
                      GridView.count(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        crossAxisCount: 2,
                        crossAxisSpacing: 10,
                        mainAxisSpacing: 10,
                        childAspectRatio: 1.45,
                        children: [
                          KpiCard(
                            label: 'TOTAL CLAIMED',
                            value: formatCurrency(totalClaimed),
                            subtitle: '${expenses.length} claims',
                          ),
                          KpiCard(
                            label: 'PENDING',
                            value: formatCurrency(pendingSum),
                            subtitle: '${pendingList.length} claims',
                            accentColor: AppColors.warning,
                            valueColor: AppColors.warning,
                          ),
                          KpiCard(
                            label: 'APPROVED',
                            value: formatCurrency(approvedSum),
                            subtitle: '${approvedList.length} claims',
                            accentColor: AppColors.success,
                            valueColor: AppColors.success,
                          ),
                          KpiCard(
                            label: 'REJECTED',
                            value: formatCurrency(rejectedSum),
                            subtitle: '${rejectedList.length} claims',
                            accentColor: AppColors.danger,
                            valueColor: AppColors.danger,
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                    ],
                  );
                }
                if (expenses.isEmpty) {
                  return const Padding(
                    padding: EdgeInsets.only(top: 24),
                    child: EmptyStateView(
                      title: 'No expense claims yet',
                      subtitle: 'Submit a reimbursement claim to get started.',
                      icon: Icons.receipt_long_outlined,
                    ),
                  );
                }
                final item = expenses[idx - 1];
                return Card(
                  child: ListTile(
                    title: Text(
                      item.title,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      '${formatCurrency(item.amount)} • ${formatDisplayDate(item.expenseDate)}'
                      '${item.description != null ? '\n${item.description}' : ''}',
                    ),
                    isThreeLine: item.description != null,
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        StatusBadge(status: item.status),
                        if (item.status.toLowerCase() == 'pending')
                          IconButton(
                            icon: const Icon(
                              Icons.delete_outline,
                              color: AppColors.danger,
                            ),
                            onPressed: () async {
                              final ok = await showConfirmDialog(
                                context,
                                title: 'Delete Expense',
                                message: 'Remove this expense entry?',
                                confirmLabel: 'Delete',
                                destructive: true,
                              );
                              if (!ok || !context.mounted) return;
                              try {
                                await ref
                                    .read(staffRepositoryProvider)
                                    .deleteExpense(item.id);
                                ref.invalidate(staffExpensesProvider);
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

  Future<void> _openCreateSheet(BuildContext context, WidgetRef ref) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => _CreateExpenseSheet(
          onCreated: () => ref.invalidate(staffExpensesProvider),
        ),
      ),
    );
  }
}

class _CreateExpenseSheet extends ConsumerStatefulWidget {
  const _CreateExpenseSheet({required this.onCreated});

  final VoidCallback onCreated;

  @override
  ConsumerState<_CreateExpenseSheet> createState() =>
      _CreateExpenseSheetState();
}

class _CreateExpenseSheetState extends ConsumerState<_CreateExpenseSheet> {
  final _formKey = GlobalKey<FormState>();
  final _titleCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  DateTime _date = DateTime.now();
  PickedFileInfo? _receipt;
  bool _submitting = false;
  int _categoryId = 1;
  String? _error;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _amountCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await ref.read(staffRepositoryProvider).createExpense(
            title: _titleCtrl.text.trim(),
            amount: double.parse(_amountCtrl.text.trim()),
            expenseDate: DateFormat('yyyy-MM-dd').format(_date),
            categoryId: _categoryId,
            description: _descCtrl.text.trim(),
            receipt: _receipt,
          );
      if (mounted) {
        Navigator.of(context).pop();
        widget.onCreated();
        showAppSnackBar(context, 'Expense submitted.');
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
    return Scaffold(
      appBar: AppBar(title: const Text('Submit Expense Claim')),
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
                    AppPickerField<int>(
                      value: _categoryId,
                      labelText: 'Category',
                      options: const [
                        AppPickerOption(value: 1, label: 'AI tools'),
                        AppPickerOption(value: 2, label: 'Travel / Transport'),
                        AppPickerOption(
                          value: 3,
                          label: 'Meals & Refreshments',
                        ),
                        AppPickerOption(value: 4, label: 'Office Supplies'),
                        AppPickerOption(value: 5, label: 'Software / Tools'),
                        AppPickerOption(value: 6, label: 'Other'),
                      ],
                      onSelected: (v) => setState(() => _categoryId = v),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _amountCtrl,
                            keyboardType:
                                const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: InputDecoration(
                              labelText: 'Amount (₹) *',
                              hintText: '0.00',
                              hintStyle: TextStyle(
                                color: AppColors.textMuted
                                    .withValues(alpha: 0.55),
                              ),
                              floatingLabelBehavior:
                                  FloatingLabelBehavior.always,
                            ),
                            validator: (v) {
                              final parsed = double.tryParse(v ?? '');
                              if (parsed == null || parsed <= 0) {
                                return 'Enter a valid amount';
                              }
                              return null;
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: InkWell(
                            onTap: () async {
                              final picked = await showDatePicker(
                                context: context,
                                initialDate: _date,
                                firstDate: DateTime(2024),
                                lastDate:
                                    DateTime.now().add(const Duration(days: 1)),
                              );
                              if (picked != null) {
                                setState(() => _date = picked);
                              }
                            },
                            child: InputDecorator(
                              decoration: const InputDecoration(
                                labelText: 'Expense date',
                                suffixIcon: Icon(
                                  Icons.calendar_today_outlined,
                                  size: 16,
                                ),
                              ),
                              child:
                                  Text(DateFormat('dd/MM/yyyy').format(_date)),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _descCtrl,
                      maxLines: 3,
                      decoration: InputDecoration(
                        labelText: 'Description',
                        hintText: 'What was this expense for?',
                        hintStyle: TextStyle(
                          color: AppColors.textMuted.withValues(alpha: 0.55),
                        ),
                        floatingLabelBehavior: FloatingLabelBehavior.always,
                      ),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final file =
                            await FileHelpers.showMediaSourceSheet(context);
                        if (file != null) setState(() => _receipt = file);
                      },
                      icon: const Icon(Icons.upload_file_outlined),
                      label: Text(
                        _receipt == null
                            ? 'Choose Receipt (JPG, PNG, PDF, WEBP)'
                            : 'Receipt: ${_receipt!.name}',
                      ),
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
                        _submitting ? null : () => Navigator.pop(context),
                    child: const Text('Cancel'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: _submitting ? null : _submit,
                    child: _submitting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text('Submit Claim'),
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

