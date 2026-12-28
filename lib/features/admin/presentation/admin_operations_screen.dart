import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/env.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../staff/domain/staff_models.dart';
import '../../staff/presentation/staff_shell.dart';
import '../../staff/presentation/staff_tasks_screen.dart';
import '../data/admin_repository.dart';
import 'admin_task_pool_screen.dart';

final adminProjectsProvider = FutureProvider<List<ProjectModel>>((ref) {
  return ref.watch(adminRepositoryProvider).getProjects();
});

final _adminProjectLeadsProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) {
  return ref.watch(adminRepositoryProvider).getTeam();
});

final adminProjectDetailProvider =
    FutureProvider.family<ProjectModel, int>((ref, id) {
  return ref.watch(adminRepositoryProvider).getProject(id);
});

final adminTasksProvider = FutureProvider<List<TaskModel>>((ref) {
  return ref.watch(adminRepositoryProvider).getTasks();
});

final adminTaskDetailProvider =
    FutureProvider.family<TaskModel, int>((ref, id) {
  return ref.watch(adminRepositoryProvider).getTask(id);
});

class AdminOperationsScreen extends ConsumerStatefulWidget {
  const AdminOperationsScreen({super.key});

  @override
  ConsumerState<AdminOperationsScreen> createState() =>
      _AdminOperationsScreenState();
}

class _AdminOperationsScreenState extends ConsumerState<AdminOperationsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final onProjects = _tabController.index == 0;

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 0,
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Projects'),
            Tab(text: 'Tasks'),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => onProjects
            ? _openCreateProject(context, ref)
            : _openCreateTask(context, ref),
        icon: const Icon(Icons.add),
        label: Text(onProjects ? 'New Project' : 'New Task'),
      ),
      body: TabBarView(
        controller: _tabController,
        children: const [
          _AdminProjectsTab(),
          _AdminTasksTab(),
        ],
      ),
    );
  }

  Future<void> _openCreateProject(BuildContext context, WidgetRef ref) async {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController();
    final clientCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final lookups = ref.read(adminLookupsProvider).asData?.value;
    int? leadId;
    String accentColor = 'indigo';
    String? department;
    DateTime? startDate;
    DateTime? dueDate;

    String fmtDate(DateTime d) =>
        '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

    final created = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Consumer(
        builder: (ctx, modalRef, _) {
          final lookups = modalRef.watch(adminLookupsProvider).asData?.value;
          return StatefulBuilder(
            builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'New Project',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.of(ctx).pop(false),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Project title *',
                      hintText: 'e.g. Apex Diagnostics — SEO & Website',
                    ),
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? 'Required' : null,
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: clientCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Client / POC',
                            hintText: 'Optional client ...',
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: accentColor,
                          decoration: const InputDecoration(
                            labelText: 'Accent color',
                          ),
                          items: const [
                            'indigo',
                            'violet',
                            'emerald',
                            'amber',
                            'rose',
                            'sky',
                          ]
                              .map(
                                (c) => DropdownMenuItem(
                                  value: c,
                                  child: Text(c),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null) {
                              setSheetState(() => accentColor = v);
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          onTap: () async {
                            final picked = await showDatePicker(
                              context: ctx,
                              initialDate: startDate ?? DateTime.now(),
                              firstDate: DateTime(2020),
                              lastDate: DateTime(2035),
                            );
                            if (picked != null) {
                              setSheetState(() => startDate = picked);
                            }
                          },
                          child: InputDecorator(
                            decoration: const InputDecoration(
                              labelText: 'Start date',
                              suffixIcon: Icon(Icons.calendar_today, size: 16),
                            ),
                            child: Text(
                              startDate != null
                                  ? fmtDate(startDate!)
                                  : 'mm/dd/yyyy',
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: InkWell(
                          onTap: () async {
                            final picked = await showDatePicker(
                              context: ctx,
                              initialDate: dueDate ?? DateTime.now(),
                              firstDate: DateTime(2020),
                              lastDate: DateTime(2035),
                            );
                            if (picked != null) {
                              setSheetState(() => dueDate = picked);
                            }
                          },
                          child: InputDecorator(
                            decoration: const InputDecoration(
                              labelText: 'Due date',
                              suffixIcon: Icon(Icons.calendar_today, size: 16),
                            ),
                            child: Text(
                              dueDate != null
                                  ? fmtDate(dueDate!)
                                  : 'mm/dd/yyyy',
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  InkWell(
                    onTap: () async {
                      final searchCtrl = TextEditingController();
                      final picked = await showModalBottomSheet<int?>(
                        context: ctx,
                        isScrollControlled: true,
                        shape: const RoundedRectangleBorder(
                          borderRadius: BorderRadius.vertical(
                            top: Radius.circular(20),
                          ),
                        ),
                        builder: (pCtx) => Consumer(
                          builder: (pCtx, pRef, _) => StatefulBuilder(
                            builder: (pCtx, setPickState) {
                              final team = pRef
                                  .watch(_adminProjectLeadsProvider)
                                  .maybeWhen(
                                    data: (m) => m,
                                    orElse: () =>
                                        const <Map<String, dynamic>>[],
                                  );
                              final q = searchCtrl.text.trim().toLowerCase();
                              final filtered = q.isEmpty
                                  ? team
                                  : team
                                      .where(
                                        (s) => (s['name'] ?? '')
                                            .toString()
                                            .toLowerCase()
                                            .contains(q),
                                      )
                                      .toList();
                              return SizedBox(
                                height: MediaQuery.of(pCtx).size.height * 0.55,
                                child: Column(
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.fromLTRB(
                                        16,
                                        16,
                                        16,
                                        8,
                                      ),
                                      child: TextField(
                                        controller: searchCtrl,
                                        onChanged: (_) => setPickState(() {}),
                                        decoration: const InputDecoration(
                                          hintText: 'Search project lead...',
                                          prefixIcon: Icon(
                                            Icons.search,
                                            size: 18,
                                          ),
                                          isDense: true,
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      child: ListView(
                                        children: [
                                          ListTile(
                                            leading: const CircleAvatar(
                                              radius: 16,
                                              child: Icon(
                                                Icons.person_off_outlined,
                                                size: 16,
                                              ),
                                            ),
                                            title: const Text('Unassigned'),
                                            onTap: () =>
                                                Navigator.pop(pCtx, -1),
                                          ),
                                          ...filtered.map((s) {
                                            final id =
                                                (s['id'] as num?)?.toInt() ?? 0;
                                            final name =
                                                (s['name'] ?? 'Member')
                                                    .toString();
                                            final dept =
                                                (s['department'] ?? '')
                                                    .toString()
                                                    .trim();
                                            final deptLabel = dept.isEmpty
                                                ? ''
                                                : dept
                                                    .split(' ')
                                                    .where((w) => w.isNotEmpty)
                                                    .map(
                                                      (w) =>
                                                          w[0].toUpperCase() +
                                                          w.substring(1),
                                                    )
                                                    .join(' ');
                                            final avatar = (s['avatar_url'] ??
                                                    s['avatar'] ??
                                                    '')
                                                .toString();
                                            return ListTile(
                                              leading: CircleAvatar(
                                                radius: 16,
                                                backgroundImage:
                                                    avatar.isNotEmpty
                                                        ? CachedNetworkImageProvider(
                                                            Env.resolveUrl(
                                                              avatar,
                                                            ),
                                                          )
                                                        : null,
                                                child: avatar.isNotEmpty
                                                    ? null
                                                    : Text(
                                                        name.isNotEmpty
                                                            ? name[0]
                                                                .toUpperCase()
                                                            : 'U',
                                                      ),
                                              ),
                                              title: Text(name),
                                              subtitle: deptLabel.isNotEmpty
                                                  ? Text(deptLabel)
                                                  : null,
                                              onTap: () =>
                                                  Navigator.pop(pCtx, id),
                                            );
                                          }),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
                      );
                      Future.delayed(
                        const Duration(milliseconds: 300),
                        searchCtrl.dispose,
                      );
                      if (picked != null) {
                        setSheetState(
                          () => leadId = picked == -1 ? null : picked,
                        );
                      }
                    },
                    child: InputDecorator(
                      decoration: const InputDecoration(
                        labelText: 'Project Lead',
                        suffixIcon: Icon(Icons.arrow_drop_down),
                      ),
                      child: Text(
                        leadId == null
                            ? 'Unassigned'
                            : (lookups?.staff
                                    .where((s) => s.id == leadId)
                                    .firstOrNull
                                    ?.name ??
                                'Unassigned'),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  InkWell(
                    onTap: () async {
                      const depts = [
                        (null, 'All / Cross-department'),
                        ('accounting & legal', 'Accounting & Legal'),
                        ('development', 'Development'),
                        ('e-commerce', 'E-Commerce'),
                        ('hr', 'Hr'),
                        ('marketing', 'Marketing'),
                        ('performance', 'Performance'),
                        ('sales', 'Sales'),
                      ];
                      final searchCtrl = TextEditingController();
                      final picked = await showModalBottomSheet<String?>(
                        context: ctx,
                        isScrollControlled: true,
                        shape: const RoundedRectangleBorder(
                          borderRadius: BorderRadius.vertical(
                            top: Radius.circular(20),
                          ),
                        ),
                        builder: (pCtx) => StatefulBuilder(
                          builder: (pCtx, setPickState) {
                            final q = searchCtrl.text.trim().toLowerCase();
                            final filtered = q.isEmpty
                                ? depts
                                : depts
                                    .where(
                                      (d) => d.$2.toLowerCase().contains(q),
                                    )
                                    .toList();
                            return SizedBox(
                              height: MediaQuery.of(pCtx).size.height * 0.5,
                              child: Column(
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      16,
                                      16,
                                      16,
                                      8,
                                    ),
                                    child: TextField(
                                      controller: searchCtrl,
                                      onChanged: (_) => setPickState(() {}),
                                      decoration: const InputDecoration(
                                        hintText: 'Search department...',
                                        prefixIcon: Icon(Icons.search, size: 18),
                                        isDense: true,
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    child: ListView(
                                      children: filtered
                                          .map(
                                            (d) => ListTile(
                                              title: Text(d.$2),
                                              onTap: () => Navigator.pop(
                                                pCtx,
                                                d.$1 ?? '__all__',
                                              ),
                                            ),
                                          )
                                          .toList(),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      );
                      Future.delayed(
                        const Duration(milliseconds: 300),
                        searchCtrl.dispose,
                      );
                      if (picked != null) {
                        setSheetState(
                          () =>
                              department = picked == '__all__' ? null : picked,
                        );
                      }
                    },
                    child: InputDecorator(
                      decoration: const InputDecoration(
                        labelText: 'Department',
                        suffixIcon: Icon(Icons.arrow_drop_down),
                      ),
                      child: Text(
                        department == null
                            ? 'All / Cross-department'
                            : department!,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: descCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: "What we're delivering (Description)",
                      hintText: 'Scope, key deliverables, or client notes...',
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.of(ctx).pop(false),
                          child: const Text('Cancel'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton(
                          onPressed: () async {
                            if (!formKey.currentState!.validate()) return;
                            try {
                              await ref
                                  .read(adminRepositoryProvider)
                                  .createProject(
                                    name: nameCtrl.text.trim(),
                                    description: descCtrl.text.trim(),
                                    deadline: dueDate != null
                                        ? fmtDate(dueDate!)
                                        : null,
                                  );
                              if (ctx.mounted) Navigator.of(ctx).pop(true);
                            } catch (e) {
                              if (ctx.mounted) {
                                showAppSnackBar(
                                  ctx,
                                  e.toString(),
                                  isError: true,
                                );
                              }
                            }
                          },
                          child: const Text('Create project'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
          );
        },
      ),
    );
    if (created == true) {
      ref.invalidate(adminProjectsProvider);
      ref.invalidate(adminLookupsProvider);
    }
  }

  Future<void> _openCreateTask(BuildContext context, WidgetRef ref) async {
    final formKey = GlobalKey<FormState>();
    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final outcomesCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    int? projectId;
    int? assigneeId;
    String priority = 'medium';
    DateTime? startDate;
    DateTime? dueDate;
    bool requiresReview = false;

    String fmtDate(DateTime d) =>
        '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

    final created = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Consumer(
        builder: (ctx, modalRef, _) {
          final projects =
              modalRef.watch(adminProjectsProvider).asData?.value ?? const [];
          final staff = modalRef
                  .watch(_adminProjectLeadsProvider)
                  .asData
                  ?.value ??
              const [];
          return StatefulBuilder(
            builder: (ctx, setSheetState) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          20,
          20,
          MediaQuery.of(ctx).viewInsets.bottom + 20,
        ),
        child: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'New Task',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Title *',
                    hintText: 'e.g. Prepare Q3 campaign deck',
                  ),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Required' : null,
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: priority,
                  decoration: const InputDecoration(labelText: 'Priority'),
                  items: const [
                    DropdownMenuItem(value: 'low', child: Text('Low')),
                    DropdownMenuItem(value: 'medium', child: Text('Medium')),
                    DropdownMenuItem(value: 'high', child: Text('High')),
                    DropdownMenuItem(value: 'urgent', child: Text('Urgent')),
                  ],
                  onChanged: (v) => priority = v ?? 'medium',
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: descCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Description',
                    hintText: 'Background and instructions...',
                  ),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: outcomesCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Expected outcomes',
                    hintText: 'What must be true for this task to be done?',
                  ),
                ),
                const SizedBox(height: 10),
                InkWell(
                  onTap: () async {
                    final searchCtrl = TextEditingController();
                    final picked = await showModalBottomSheet<int?>(
                      context: ctx,
                      isScrollControlled: true,
                      shape: const RoundedRectangleBorder(
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(20),
                        ),
                      ),
                      builder: (pCtx) => StatefulBuilder(
                        builder: (pCtx, setPickState) {
                          final q = searchCtrl.text.trim().toLowerCase();
                          final filtered = q.isEmpty
                              ? projects
                              : projects
                                  .where(
                                    (p) => p.name.toLowerCase().contains(q),
                                  )
                                  .toList();
                          return SizedBox(
                            height: MediaQuery.of(pCtx).size.height * 0.55,
                            child: Column(
                              children: [
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    16,
                                    16,
                                    16,
                                    8,
                                  ),
                                  child: TextField(
                                    controller: searchCtrl,
                                    onChanged: (_) => setPickState(() {}),
                                    decoration: const InputDecoration(
                                      hintText: 'Search project...',
                                      prefixIcon: Icon(Icons.search, size: 18),
                                      isDense: true,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: ListView(
                                    children: [
                                      ListTile(
                                        leading: const CircleAvatar(
                                          radius: 16,
                                          child: Icon(
                                            Icons.folder_off_outlined,
                                            size: 16,
                                          ),
                                        ),
                                        title: const Text('No project'),
                                        onTap: () => Navigator.pop(pCtx, -1),
                                      ),
                                      ...filtered.map(
                                        (p) => ListTile(
                                          leading: const CircleAvatar(
                                            radius: 16,
                                            child: Icon(
                                              Icons.folder_outlined,
                                              size: 16,
                                            ),
                                          ),
                                          title: Text(p.name),
                                          subtitle: (p.customerName ?? '')
                                                  .isNotEmpty
                                              ? Text(p.customerName!)
                                              : null,
                                          onTap: () =>
                                              Navigator.pop(pCtx, p.id),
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
                    );
                    Future.delayed(
                      const Duration(milliseconds: 300),
                      searchCtrl.dispose,
                    );
                    if (picked != null) {
                      setSheetState(
                        () => projectId = picked == -1 ? null : picked,
                      );
                    }
                  },
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Project',
                      suffixIcon: Icon(Icons.arrow_drop_down),
                    ),
                    child: Text(
                      projectId == null
                          ? 'No project'
                          : (projects
                                  .where((p) => p.id == projectId)
                                  .firstOrNull
                                  ?.name ??
                              'No project'),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: () async {
                          final picked = await showDatePicker(
                            context: ctx,
                            initialDate: startDate ?? DateTime.now(),
                            firstDate: DateTime(2020),
                            lastDate: DateTime(2035),
                          );
                          if (picked != null) {
                            setSheetState(() => startDate = picked);
                          }
                        },
                        child: InputDecorator(
                          decoration: const InputDecoration(
                            labelText: 'Start date',
                            suffixIcon: Icon(Icons.calendar_today, size: 16),
                          ),
                          child: Text(
                            startDate != null
                                ? fmtDate(startDate!)
                                : 'mm/dd/yyyy',
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: InkWell(
                        onTap: () async {
                          final picked = await showDatePicker(
                            context: ctx,
                            initialDate: dueDate ?? DateTime.now(),
                            firstDate: DateTime(2020),
                            lastDate: DateTime(2035),
                          );
                          if (picked != null) {
                            setSheetState(() => dueDate = picked);
                          }
                        },
                        child: InputDecorator(
                          decoration: const InputDecoration(
                            labelText: 'Due date',
                            suffixIcon: Icon(Icons.calendar_today, size: 16),
                          ),
                          child: Text(
                            dueDate != null
                                ? fmtDate(dueDate!)
                                : 'mm/dd/yyyy',
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                InkWell(
                  onTap: () async {
                    final searchCtrl = TextEditingController();
                    final picked = await showModalBottomSheet<int?>(
                      context: ctx,
                      isScrollControlled: true,
                      shape: const RoundedRectangleBorder(
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(20),
                        ),
                      ),
                      builder: (pCtx) => StatefulBuilder(
                        builder: (pCtx, setPickState) {
                          final q = searchCtrl.text.trim().toLowerCase();
                          final filtered = q.isEmpty
                              ? staff
                              : staff
                                  .where(
                                    (s) => (s['name'] ?? '')
                                        .toString()
                                        .toLowerCase()
                                        .contains(q),
                                  )
                                  .toList();
                          return SizedBox(
                            height: MediaQuery.of(pCtx).size.height * 0.55,
                            child: Column(
                              children: [
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    16,
                                    16,
                                    16,
                                    8,
                                  ),
                                  child: TextField(
                                    controller: searchCtrl,
                                    onChanged: (_) => setPickState(() {}),
                                    decoration: const InputDecoration(
                                      hintText: 'Search assignee...',
                                      prefixIcon: Icon(Icons.search, size: 18),
                                      isDense: true,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: ListView(
                                    children: [
                                      ListTile(
                                        leading: const CircleAvatar(
                                          radius: 16,
                                          child: Icon(
                                            Icons.person_outline,
                                            size: 16,
                                          ),
                                        ),
                                        title: const Text('Me (default)'),
                                        onTap: () => Navigator.pop(pCtx, -1),
                                      ),
                                      ...filtered.map((s) {
                                        final id =
                                            (s['id'] as num?)?.toInt() ?? 0;
                                        final name =
                                            (s['name'] ?? 'Member').toString();
                                        final dept = (s['department'] ?? '')
                                            .toString()
                                            .trim();
                                        final deptLabel = dept.isEmpty
                                            ? ''
                                            : dept
                                                .split(' ')
                                                .where((w) => w.isNotEmpty)
                                                .map(
                                                  (w) =>
                                                      w[0].toUpperCase() +
                                                      w.substring(1),
                                                )
                                                .join(' ');
                                        final avatar = (s['avatar_url'] ??
                                                s['avatar'] ??
                                                '')
                                            .toString();
                                        return ListTile(
                                          leading: CircleAvatar(
                                            radius: 16,
                                            backgroundImage: avatar.isNotEmpty
                                                ? CachedNetworkImageProvider(
                                                    Env.resolveUrl(avatar),
                                                  )
                                                : null,
                                            child: avatar.isNotEmpty
                                                ? null
                                                : Text(
                                                    name.isNotEmpty
                                                        ? name[0].toUpperCase()
                                                        : 'U',
                                                  ),
                                          ),
                                          title: Text(name),
                                          subtitle: deptLabel.isNotEmpty
                                              ? Text(deptLabel)
                                              : null,
                                          onTap: () => Navigator.pop(pCtx, id),
                                        );
                                      }),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    );
                    Future.delayed(
                      const Duration(milliseconds: 300),
                      searchCtrl.dispose,
                    );
                    if (picked != null) {
                      setSheetState(
                        () => assigneeId = picked == -1 ? null : picked,
                      );
                    }
                  },
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Assign to',
                      suffixIcon: Icon(Icons.arrow_drop_down),
                    ),
                    child: Text(
                      assigneeId == null
                          ? 'Me (default)'
                          : (staff
                                  .where(
                                    (s) =>
                                        (s['id'] as num?)?.toInt() ==
                                        assigneeId,
                                  )
                                  .firstOrNull?['name']
                                  ?.toString() ??
                              'Me (default)'),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Requires review before completion',
                    style: TextStyle(fontSize: 13),
                  ),
                  value: requiresReview,
                  onChanged: (v) =>
                      setSheetState(() => requiresReview = v ?? false),
                ),
                TextFormField(
                  controller: notesCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Assignment notes',
                    hintText: 'Context for the assignee',
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(ctx).pop(false),
                        child: const Text('Cancel'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        onPressed: () async {
                          if (!formKey.currentState!.validate()) return;
                          try {
                            await ref.read(adminRepositoryProvider).createTask(
                                  title: titleCtrl.text.trim(),
                                  projectId: projectId,
                                  assigneeId: assigneeId,
                                  priority: priority,
                                  description: descCtrl.text.trim(),
                                );
                            if (ctx.mounted) Navigator.of(ctx).pop(true);
                          } catch (e) {
                            if (ctx.mounted) {
                              showAppSnackBar(ctx, e.toString(), isError: true);
                            }
                          }
                        },
                        child: const Text('Create task'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
          ),
          );
        },
      ),
    );
    if (created == true) ref.invalidate(adminTasksProvider);
  }
}

class _AdminProjectsTab extends ConsumerStatefulWidget {
  const _AdminProjectsTab();

  @override
  ConsumerState<_AdminProjectsTab> createState() => _AdminProjectsTabState();
}

class _AdminProjectsTabState extends ConsumerState<_AdminProjectsTab> {
  String _statusFilter = 'active';
  String _departmentFilter = 'all';
  final _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final asyncProjects = ref.watch(adminProjectsProvider);
    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(adminProjectsProvider),
      child: asyncProjects.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorStateView(
          error: e,
          onRetry: () => ref.invalidate(adminProjectsProvider),
        ),
        data: (projects) {
          final activeCount = projects
              .where((p) => p.status.toLowerCase() != 'completed' && p.status.toLowerCase() != 'archived')
              .length;
          final completedCount =
              projects.where((p) => p.status.toLowerCase() == 'completed').length;
          final archivedCount =
              projects.where((p) => p.status.toLowerCase() == 'archived').length;

          final departments = projects
              .map((p) => (p.department ?? '').trim())
              .where((d) => d.isNotEmpty)
              .toSet()
              .toList()
            ..sort();

          final filtered = projects.where((p) {
            final s = p.status.toLowerCase();
            if (_statusFilter == 'active' &&
                (s == 'completed' || s == 'archived')) {
              return false;
            }
            if (_statusFilter == 'completed' && s != 'completed') return false;
            if (_statusFilter == 'archived' && s != 'archived') return false;
            if (_departmentFilter != 'all' &&
                (p.department ?? '').toLowerCase() !=
                    _departmentFilter.toLowerCase()) {
              return false;
            }
            if (_query.isNotEmpty) {
              final q = _query.toLowerCase();
              final matchName = p.name.toLowerCase().contains(q);
              final matchClient =
                  (p.customerName ?? '').toLowerCase().contains(q);
              if (!matchName && !matchClient) return false;
            }
            return true;
          }).toList();

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Overview',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: _ProjectStatBox(
                              label: 'IN PROGRESS',
                              value: '$activeCount',
                              color: AppColors.primary,
                              bg: const Color(0xFFEEF2FF),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _ProjectStatBox(
                              label: 'COMPLETED',
                              value: '$completedCount',
                              color: AppColors.success,
                              bg: const Color(0xFFECFDF5),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _ProjectStatBox(
                              label: 'ARCHIVED',
                              value: '$archivedCount',
                              color: AppColors.textMuted,
                              bg: AppColors.surfaceMuted,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _FilterChipBtn(
                      label: 'Active $activeCount',
                      selected: _statusFilter == 'active',
                      onTap: () => setState(() => _statusFilter = 'active'),
                    ),
                    _FilterChipBtn(
                      label: 'Completed $completedCount',
                      selected: _statusFilter == 'completed',
                      onTap: () => setState(() => _statusFilter = 'completed'),
                    ),
                    _FilterChipBtn(
                      label: 'All ${projects.length}',
                      selected: _statusFilter == 'all',
                      onTap: () => setState(() => _statusFilter = 'all'),
                    ),
                    _FilterChipBtn(
                      label: 'Archived $archivedCount',
                      selected: _statusFilter == 'archived',
                      onTap: () => setState(() => _statusFilter = 'archived'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _searchCtrl,
                onChanged: (v) => setState(() => _query = v.trim()),
                decoration: const InputDecoration(
                  hintText: 'Search project or client...',
                  prefixIcon: Icon(Icons.search, size: 18),
                  isDense: true,
                ),
              ),
              if (departments.isNotEmpty) ...[
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: _departmentFilter,
                  isDense: true,
                  decoration: const InputDecoration(isDense: true),
                  items: [
                    const DropdownMenuItem(
                      value: 'all',
                      child: Text('All departments'),
                    ),
                    ...departments.map(
                      (d) => DropdownMenuItem(value: d, child: Text(d)),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _departmentFilter = v);
                  },
                ),
              ],
              const SizedBox(height: 12),
              if (filtered.isEmpty)
                const EmptyStateView(
                  title: 'No projects match filters',
                  icon: Icons.folder_open_outlined,
                )
              else
                ...filtered.map((p) {
                  final progress = (p.progress.clamp(0, 100)) / 100.0;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Card(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => context.push('/admin/projects/${p.id}'),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      p.name,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 15,
                                      ),
                                    ),
                                  ),
                                  StatusBadge(status: p.status),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                [
                                  p.customerName ?? 'Internal',
                                  if ((p.department ?? '').isNotEmpty)
                                    p.department!,
                                ].join(' • '),
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textMuted,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    '${p.tasksCompleted}/${p.tasksTotal} tasks done',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    '${p.progress}%',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: LinearProgressIndicator(
                                  value: progress,
                                  minHeight: 6,
                                  backgroundColor: AppColors.surfaceMuted,
                                  valueColor: const AlwaysStoppedAnimation(
                                    AppColors.primary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }),
            ],
          );
        },
      ),
    );
  }
}

class _ProjectStatBox extends StatelessWidget {
  const _ProjectStatBox({
    required this.label,
    required this.value,
    required this.color,
    required this.bg,
  });

  final String label;
  final String value;
  final Color color;
  final Color bg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterChipBtn extends StatelessWidget {
  const _FilterChipBtn({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => onTap(),
      ),
    );
  }
}

class _AdminTasksTab extends ConsumerStatefulWidget {
  const _AdminTasksTab();

  @override
  ConsumerState<_AdminTasksTab> createState() => _AdminTasksTabState();
}

class _AdminTasksTabState extends ConsumerState<_AdminTasksTab> {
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
    final asyncTasks = ref.watch(adminTasksProvider);
    const statuses = [
      ('all', 'All'),
      ('open', 'Open'),
      ('in_progress', 'In Progress'),
      ('in_review', 'In Review'),
      ('rework', 'Rework'),
      ('completed', 'Completed'),
    ];

    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(adminTasksProvider),
      child: asyncTasks.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorStateView(
          error: e,
          onRetry: () => ref.invalidate(adminTasksProvider),
        ),
        data: (tasks) {
          final filtered = tasks.where((t) {
            if (_statusFilter != 'all' &&
                t.status.toLowerCase() != _statusFilter) {
              return false;
            }
            if (_query.isNotEmpty) {
              final q = _query.toLowerCase();
              final matchTitle = t.title.toLowerCase().contains(q);
              final matchProject =
                  (t.projectName ?? '').toLowerCase().contains(q);
              final matchAssignee =
                  (t.assigneeName ?? '').toLowerCase().contains(q);
              if (!matchTitle && !matchProject && !matchAssignee) return false;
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
                      avatar: const Icon(Icons.workspaces_outlined, size: 16),
                      label: const Text('Task Pool & Team'),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const AdminTaskPoolScreen(),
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
                    hintText: 'Search tasks by title, project, assignee...',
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
                        title: 'No matching tasks',
                        icon: Icons.task_alt_outlined,
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: filtered.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, idx) {
              final t = filtered[idx];
              return Card(
                child: ListTile(
                  onTap: () => context.push('/admin/tasks/${t.id}'),
                  title: Text(
                    t.title,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    '${t.projectName ?? 'General'} • ${t.assigneeName ?? 'Unassigned'}',
                  ),
                  trailing: StatusBadge(status: t.status),
                ),
              );
            },
          ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class AdminProjectDetailScreen extends ConsumerWidget {
  const AdminProjectDetailScreen({super.key, required this.projectId});

  final int projectId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncProject = ref.watch(adminProjectDetailProvider(projectId));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin Project Detail'),
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_outline, color: AppColors.danger),
            onPressed: () async {
              final ok = await showConfirmDialog(
                context,
                title: 'Delete Project',
                message: 'Delete this project?',
                confirmLabel: 'Delete',
                destructive: true,
              );
              if (!ok || !context.mounted) return;
              await ref.read(adminRepositoryProvider).deleteProject(projectId);
              ref.invalidate(adminProjectsProvider);
              if (context.mounted) context.pop();
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final titleCtrl = TextEditingController();
          final bodyCtrl = TextEditingController();
          final saved = await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('Add Progress Update'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: titleCtrl,
                    decoration: const InputDecoration(labelText: 'Title'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: bodyCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(labelText: 'Details'),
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
                    await ref.read(adminRepositoryProvider).createProjectUpdate(
                          projectId,
                          title: titleCtrl.text.trim(),
                          body: bodyCtrl.text.trim(),
                        );
                    if (ctx.mounted) Navigator.of(ctx).pop(true);
                  },
                  child: const Text('Post'),
                ),
              ],
            ),
          );
          if (saved == true) {
            ref.invalidate(adminProjectDetailProvider(projectId));
          }
        },
        icon: const Icon(Icons.add_comment_outlined),
        label: const Text('Add Update'),
      ),
      body: asyncProject.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorStateView(
          error: e,
          onRetry: () => ref.invalidate(adminProjectDetailProvider(projectId)),
        ),
        data: (project) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: AppColors.heroGradient,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          (project.customerName ?? 'INTERNAL').toUpperCase(),
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.6,
                          ),
                        ),
                      ),
                      StatusBadge(status: project.status, color: Colors.white),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    project.name,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Deadline: ${formatDisplayDate(project.deadline)}',
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Work',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          '${project.progress}% (${project.tasksCompleted}/${project.tasksTotal} tasks)',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: (project.progress.clamp(0, 100)) / 100.0,
                        minHeight: 7,
                        backgroundColor: AppColors.surfaceMuted,
                        valueColor: const AlwaysStoppedAnimation(
                          AppColors.primary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            const SectionHeader(title: 'Tasks'),
            const SizedBox(height: 8),
            if (project.tasks.isEmpty)
              const Text(
                'No tasks in this project.',
                style: TextStyle(color: AppColors.textMuted),
              )
            else
              ...project.tasks.map(
                (t) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Card(
                    child: ListTile(
                      onTap: () => context.push('/admin/tasks/${t.id}'),
                      title: Text(
                        t.title,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        [
                          if ((t.assigneeName ?? '').isNotEmpty)
                            t.assigneeName!,
                          if ((t.dueDate ?? '').isNotEmpty)
                            'Due ${formatDisplayDate(t.dueDate)}',
                        ].join(' • '),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          StatusBadge(status: t.priority),
                          const SizedBox(width: 6),
                          StatusBadge(status: t.status),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 16),
            const SectionHeader(title: 'Updates'),
            const SizedBox(height: 8),
            if (project.updates.isEmpty)
              const Text(
                'No updates yet.',
                style: TextStyle(color: AppColors.textMuted),
              )
            else
              ...project.updates.map(
                (u) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Card(
                    child: ListTile(
                      title: Text(u.title),
                      subtitle: Text(
                        '${u.body}\n${formatDisplayDateTime(u.createdAt)}',
                      ),
                      isThreeLine: true,
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline, size: 18),
                        onPressed: () async {
                          await ref
                              .read(adminRepositoryProvider)
                              .deleteProjectUpdate(projectId, u.id);
                          ref.invalidate(adminProjectDetailProvider(projectId));
                        },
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
}

class AdminTaskDetailScreen extends ConsumerStatefulWidget {
  const AdminTaskDetailScreen({super.key, required this.taskId});

  final int taskId;

  @override
  ConsumerState<AdminTaskDetailScreen> createState() =>
      _AdminTaskDetailScreenState();
}

class _AdminTaskDetailScreenState extends ConsumerState<AdminTaskDetailScreen> {
  final _commentCtrl = TextEditingController();
  final _subtaskCtrl = TextEditingController();

  @override
  void dispose() {
    _commentCtrl.dispose();
    _subtaskCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final asyncTask = ref.watch(adminTaskDetailProvider(widget.taskId));
    const statuses = [
      'open',
      'in_progress',
      'rework',
      'blocked',
      'on_hold',
      'in_review',
      'completed',
      'cancelled',
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin Task Detail'),
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_outline, color: AppColors.danger),
            onPressed: () async {
              final ok = await showConfirmDialog(
                context,
                title: 'Delete Task',
                message: 'Delete this task?',
                confirmLabel: 'Delete',
                destructive: true,
              );
              if (!ok || !context.mounted) return;
              await ref
                  .read(adminRepositoryProvider)
                  .deleteTask(widget.taskId);
              ref.invalidate(adminTasksProvider);
              if (context.mounted) context.pop();
            },
          ),
        ],
      ),
      body: asyncTask.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorStateView(
          error: e,
          onRetry: () => ref.invalidate(adminTaskDetailProvider(widget.taskId)),
        ),
        data: (task) {
          final currentStatus =
              statuses.contains(task.status) ? task.status : 'open';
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
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                gradient: AppColors.heroGradient,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text(
                                        'TSK-${task.id.toString().padLeft(5, '0')}',
                                        style: const TextStyle(
                                          color: Colors.white70,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      if ((task.projectName ?? '').isNotEmpty) ...[
                                        const SizedBox(width: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: Colors.white.withValues(
                                              alpha: 0.16,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                          ),
                                          child: Text(
                                            task.projectName!,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 11,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    task.title,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium
                                        ?.copyWith(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w800,
                                        ),
                                  ),
                                  const SizedBox(height: 10),
                                  Wrap(
                                    spacing: 8,
                                    children: [
                                      StatusBadge(status: task.priority),
                                      StatusBadge(status: task.status),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                CircleAvatar(
                                  radius: 14,
                                  backgroundColor: AppColors.primaryDark,
                                  backgroundImage: (task.assigneeAvatar !=
                                              null &&
                                          task.assigneeAvatar!.isNotEmpty)
                                      ? CachedNetworkImageProvider(
                                          Env.resolveUrl(task.assigneeAvatar),
                                        )
                                      : null,
                                  child: (task.assigneeAvatar != null &&
                                          task.assigneeAvatar!.isNotEmpty)
                                      ? null
                                      : Text(
                                          (task.assigneeName ?? 'U').isNotEmpty
                                              ? (task.assigneeName ?? 'U')[0]
                                                  .toUpperCase()
                                              : 'U',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    task.assigneeName ?? 'Unassigned',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                if ((task.dueDate ?? '').isNotEmpty)
                                  Text(
                                    'Due ${formatDisplayDate(task.dueDate)}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.textMuted,
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            DropdownButtonFormField<String>(
                              initialValue: currentStatus,
                              menuMaxHeight: 240,
                              decoration:
                                  const InputDecoration(labelText: 'Status'),
                              items: statuses
                                  .map(
                                    (s) => DropdownMenuItem(
                                      value: s,
                                      child: Text(
                                        s.replaceAll('_', ' ').toUpperCase(),
                                      ),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) async {
                                if (v == null || v == task.status) return;
                                await ref
                                    .read(adminRepositoryProvider)
                                    .updateTaskStatus(widget.taskId, v);
                                ref.invalidate(
                                  adminTaskDetailProvider(widget.taskId),
                                );
                                ref.invalidate(adminTasksProvider);
                              },
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              children: [
                                OutlinedButton.icon(
                                  onPressed: () async {
                                    final ctrl = TextEditingController();
                                    final reason = await showDialog<String>(
                                      context: context,
                                      builder: (dCtx) => AlertDialog(
                                        title: const Text('Escalate Task'),
                                        content: TextField(
                                          controller: ctrl,
                                          decoration: const InputDecoration(
                                            hintText: 'Reason for escalation...',
                                          ),
                                        ),
                                        actions: [
                                          TextButton(
                                            onPressed: () =>
                                                Navigator.pop(dCtx),
                                            child: const Text('Cancel'),
                                          ),
                                          FilledButton(
                                            onPressed: () => Navigator.pop(
                                              dCtx,
                                              ctrl.text.trim(),
                                            ),
                                            child: const Text('Escalate'),
                                          ),
                                        ],
                                      ),
                                    );
                                    Future.delayed(
                                      const Duration(milliseconds: 300),
                                      ctrl.dispose,
                                    );
                                    if (reason == null || reason.isEmpty) {
                                      return;
                                    }
                                    await ref
                                        .read(adminRepositoryProvider)
                                        .escalateTask(widget.taskId, reason);
                                    ref.invalidate(
                                      adminTaskDetailProvider(widget.taskId),
                                    );
                                    if (context.mounted) {
                                      showAppSnackBar(
                                        context,
                                        'Task escalated.',
                                      );
                                    }
                                  },
                                  icon: const Icon(
                                    Icons.priority_high,
                                    size: 16,
                                  ),
                                  label: const Text('Escalate'),
                                ),
                                OutlinedButton.icon(
                                  onPressed: () async {
                                    final ctrl = TextEditingController();
                                    final notes = await showDialog<String>(
                                      context: context,
                                      builder: (dCtx) => AlertDialog(
                                        title: const Text('Request Rework'),
                                        content: TextField(
                                          controller: ctrl,
                                          decoration: const InputDecoration(
                                            hintText: 'Rework notes...',
                                          ),
                                        ),
                                        actions: [
                                          TextButton(
                                            onPressed: () =>
                                                Navigator.pop(dCtx),
                                            child: const Text('Cancel'),
                                          ),
                                          FilledButton(
                                            onPressed: () => Navigator.pop(
                                              dCtx,
                                              ctrl.text.trim(),
                                            ),
                                            child: const Text('Send Rework'),
                                          ),
                                        ],
                                      ),
                                    );
                                    Future.delayed(
                                      const Duration(milliseconds: 300),
                                      ctrl.dispose,
                                    );
                                    if (notes == null || notes.isEmpty) return;
                                    await ref
                                        .read(adminRepositoryProvider)
                                        .reworkTask(widget.taskId, notes);
                                    ref.invalidate(
                                      adminTaskDetailProvider(widget.taskId),
                                    );
                                    if (context.mounted) {
                                      showAppSnackBar(
                                        context,
                                        'Sent for rework.',
                                      );
                                    }
                                  },
                                  icon: const Icon(Icons.replay, size: 16),
                                  label: const Text('Rework'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    const SectionHeader(title: 'Subtasks'),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _subtaskCtrl,
                            decoration: const InputDecoration(
                              hintText: 'Add a subtask...',
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton.filled(
                          onPressed: () async {
                            final title = _subtaskCtrl.text.trim();
                            if (title.isEmpty) return;
                            try {
                              await ref
                                  .read(adminRepositoryProvider)
                                  .createTaskSubtask(widget.taskId, title);
                              _subtaskCtrl.clear();
                              ref.invalidate(
                                adminTaskDetailProvider(widget.taskId),
                              );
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
                          icon: const Icon(Icons.add),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ...task.subtasks.map(
                      (s) => Card(
                        margin: const EdgeInsets.only(bottom: 6),
                        child: CheckboxListTile(
                          value: s.isCompleted,
                          title: Text(
                            s.title,
                            style: TextStyle(
                              decoration: s.isCompleted
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                          ),
                          onChanged: (v) async {
                            if (v == null) return;
                            await ref
                                .read(adminRepositoryProvider)
                                .toggleTaskSubtask(widget.taskId, s.id, v);
                            ref.invalidate(
                              adminTaskDetailProvider(widget.taskId),
                            );
                          },
                          secondary: IconButton(
                            icon: const Icon(
                              Icons.delete_outline,
                              size: 18,
                              color: AppColors.danger,
                            ),
                            onPressed: () async {
                              await ref
                                  .read(adminRepositoryProvider)
                                  .deleteTaskSubtask(widget.taskId, s.id);
                              ref.invalidate(
                                adminTaskDetailProvider(widget.taskId),
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    const SectionHeader(title: 'Comments'),
                    const SizedBox(height: 8),
                    ...task.comments.map(
                      (c) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Card(
                          child: ListTile(
                            title: Text(c.authorName ?? 'User'),
                            subtitle: Text(
                              '${c.body}\n${formatDisplayDateTime(c.createdAt)}',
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
                          controller: _commentCtrl,
                          decoration: const InputDecoration(
                            hintText: 'Add comment...',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        onPressed: () async {
                          if (_commentCtrl.text.trim().isEmpty) return;
                          await ref
                              .read(adminRepositoryProvider)
                              .addTaskComment(
                                widget.taskId,
                                _commentCtrl.text.trim(),
                              );
                          _commentCtrl.clear();
                          ref.invalidate(
                            adminTaskDetailProvider(widget.taskId),
                          );
                        },
                        icon: const Icon(Icons.send),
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

