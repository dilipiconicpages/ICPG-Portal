import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/network/api_response.dart';
import '../../../core/widgets/file_helpers.dart';
import '../../staff/domain/staff_models.dart';
import '../domain/admin_models.dart';

final adminRepositoryProvider = Provider<AdminRepository>(
  (ref) => AdminRepository(ref.watch(apiClientProvider)),
);

final adminLookupsProvider = FutureProvider<AdminLookups>((ref) {
  return ref.watch(adminRepositoryProvider).getLookups();
});

final adminServicePackagesProvider = FutureProvider<List<LookupOption>>((ref) {
  return ref.watch(adminRepositoryProvider).getServicePackages();
});

class AdminRepository {
  AdminRepository(this._apiClient);

  final ApiClient _apiClient;

  // Lookups & Dashboard
  Future<AdminLookups> getLookups() async {
    final data = await _apiClient.get(ApiEndpoints.adminLookups);
    return AdminLookups.fromJson(asMap(data));
  }

  Future<List<LookupOption>> getServicePackages() async {
    try {
      final data = await _apiClient.get(ApiEndpoints.adminLookupsServices);
      final list = extractMapList(
        data,
        keys: const [
          'services',
          'service_packages',
          'packages',
          'items',
          'data',
        ],
      ).map(LookupOption.fromJson).toList();
      if (list.isNotEmpty) return list;
    } catch (_) {}
    final lookups = await getLookups();
    return lookups.services;
  }

  Future<StaffDashboardData> getDashboard() async {
    final data = await _apiClient.get(ApiEndpoints.adminDashboard);
    return StaffDashboardData.fromJson(asMap(data));
  }

  Future<Map<String, dynamic>> getDashboardBreakdown() async {
    final data = await _apiClient.get(ApiEndpoints.adminDashboardBreakdown);
    return asMap(data);
  }

  // Leads
  Future<List<LeadModel>> getLeads({String? status}) async {
    final all = <LeadModel>[];
    var page = 1;
    while (true) {
      final data = await _apiClient.get(
        ApiEndpoints.adminLeads,
        queryParameters: {
          'page': page,
          'per_page': 100,
          'status': ?status,
        },
      );
      final items = extractMapList(
        data,
        keys: const ['leads', 'items', 'data'],
      ).map(LeadModel.fromJson).toList();
      all.addAll(items);

      final map = asMap(data);
      final pagination = asMap(map['pagination']);
      final hasMore = pagination['has_more'] == true;
      if (!hasMore || items.isEmpty) break;
      page++;
    }
    return all;
  }

  Future<Map<String, dynamic>> getLeadStats() async {
    final data = await _apiClient.get(ApiEndpoints.adminLeadsStats);
    return asMap(data);
  }

  Future<LeadModel> getLead(int id) async {
    final data = await _apiClient.get(ApiEndpoints.adminLead(id));
    final map = asMap(data);
    return LeadModel.fromJson(map['lead'] is Map ? asMap(map['lead']) : map);
  }

  Future<void> createLead({
    required String name,
    String? email,
    String? phone,
    String? company,
    String? source,
    String? status,
    double? estimatedValue,
  }) =>
      _apiClient.post(
        ApiEndpoints.adminLeads,
        data: {
          'name': name,
          if (email != null && email.isNotEmpty) 'email': email,
          if (phone != null && phone.isNotEmpty) 'phone': phone,
          if (company != null && company.isNotEmpty) 'company': company,
          if (source != null && source.isNotEmpty) 'source': source,
          if (status != null && status.isNotEmpty) 'status': status,
          'estimated_value': ?estimatedValue,
        },
      );

  Future<void> updateLead(int id, Map<String, dynamic> payload) =>
      _apiClient.put(ApiEndpoints.adminLead(id), data: payload);

  Future<void> deleteLead(int id) =>
      _apiClient.delete(ApiEndpoints.adminLead(id));

  Future<void> updateLeadStatus(int id, String status, {String? notes}) =>
      _apiClient.patch(
        ApiEndpoints.adminLeadStatus(id),
        data: {
          'status': status,
          if (notes != null && notes.isNotEmpty) 'notes': notes,
        },
      );

  Future<void> addLeadNote(int id, String note, {bool? isInternal}) =>
      _apiClient.post(
        ApiEndpoints.adminLeadNotes(id),
        data: {
          'note': note,
          'body': note,
          if (isInternal != null) 'is_internal': isInternal,
        },
      );

  Future<void> deleteLeadNote(int leadId, int noteId) =>
      _apiClient.delete(ApiEndpoints.adminLeadNote(leadId, noteId));

  Future<void> addLeadFollowup(
    int id, {
    required String title,
    required String scheduledAt,
    String? notes,
  }) =>
      _apiClient.post(
        ApiEndpoints.adminLeadFollowups(id),
        data: {
          'title': title,
          'scheduled_at': scheduledAt,
          if (notes != null && notes.isNotEmpty) 'notes': notes,
        },
      );

  Future<void> completeLeadFollowup(int leadId, int followupId) =>
      _apiClient.post(ApiEndpoints.adminLeadFollowupComplete(leadId, followupId));

  Future<void> convertLead(int id) =>
      _apiClient.post(ApiEndpoints.adminLeadConvert(id));

  // Task Pool & Team
  Future<List<Map<String, dynamic>>> getTeam({
    String? search,
    String? department,
  }) async {
    final data = await _apiClient.get(
      ApiEndpoints.adminTeam,
      queryParameters: {
        if (search != null && search.isNotEmpty) 'search': search,
        if (department != null && department.isNotEmpty)
          'department': department,
      },
    );
    return extractMapList(data, keys: const ['team', 'members', 'items', 'data']);
  }

  Future<Map<String, dynamic>> getTeamMemberTasks(
    int userId, {
    String? status,
    bool? overdue,
  }) async {
    final data = await _apiClient.get(
      ApiEndpoints.adminTeamMemberTasks(userId),
      queryParameters: {
        if (status != null && status.isNotEmpty) 'status': status,
        if (overdue == true) 'overdue': 1,
      },
    );
    return asMap(data);
  }

  Future<Map<String, dynamic>> getTaskPool({String tab = 'team'}) async {
    final data = await _apiClient.get(
      ApiEndpoints.adminTaskPool,
      queryParameters: {'tab': tab},
    );
    return asMap(data);
  }

  Future<void> escalateTask(int id, String reason) => _apiClient.post(
        ApiEndpoints.adminTaskEscalate(id),
        data: {'reason': reason},
      );

  Future<void> reworkTask(int id, String notes, {String? dueDate}) =>
      _apiClient.post(
        ApiEndpoints.adminTaskRework(id),
        data: {
          'notes': notes,
          if (dueDate != null && dueDate.isNotEmpty) 'due_date': dueDate,
        },
      );

  Future<void> reviewTask(int id, String decision, {String? notes}) =>
      _apiClient.post(
        ApiEndpoints.adminTaskReviewDecide(id),
        data: {
          'decision': decision,
          if (notes != null && notes.isNotEmpty) 'notes': notes,
        },
      );

  Future<void> reassignLead(int id, int assignedTo, {String? notes}) =>
      _apiClient.post(
        ApiEndpoints.adminLeadReassign(id),
        data: {
          'assigned_to': assignedTo,
          if (notes != null && notes.isNotEmpty) 'notes': notes,
        },
      );

  Future<void> bulkReassignLeads(List<int> leadIds, int assignedTo) =>
      _apiClient.post(
        ApiEndpoints.adminLeadsBulkReassign,
        data: {'lead_ids': leadIds, 'assigned_to': assignedTo},
      );

  Future<List<LeadModel>> getLeadsTrash({String? search, String? status}) async {
    final data = await _apiClient.get(
      ApiEndpoints.adminLeadsTrash,
      queryParameters: {
        if (search != null && search.isNotEmpty) 'search': search,
        if (status != null && status.isNotEmpty) 'status': status,
      },
    );
    return extractMapList(
      data,
      keys: const ['leads', 'items', 'data'],
    ).map(LeadModel.fromJson).toList();
  }

  Future<void> restoreLead(int id) =>
      _apiClient.post(ApiEndpoints.adminLeadRestore(id));

  Future<void> forceDeleteLead(int id) =>
      _apiClient.delete(ApiEndpoints.adminLeadForceDelete(id));

  Future<Map<String, dynamic>> getFollowups({
    int? employeeId,
    String? filterStatus,
    String? filterType,
  }) async {
    final data = await _apiClient.get(
      ApiEndpoints.adminFollowups,
      queryParameters: {
        if (employeeId != null) 'employee_id': employeeId,
        if (filterStatus != null && filterStatus.isNotEmpty)
          'filter_status': filterStatus,
        if (filterType != null && filterType.isNotEmpty)
          'filter_type': filterType,
      },
    );
    return asMap(data);
  }

  Future<List<Map<String, dynamic>>> getLeadSegments() async {
    final data = await _apiClient.get(ApiEndpoints.adminLeadSegments);
    return extractMapList(data, keys: const ['segments', 'items', 'data']);
  }

  Future<Map<String, dynamic>> getLeadSegmentFields() async {
    final data = await _apiClient.get(ApiEndpoints.adminLeadSegmentFields);
    return asMap(data);
  }

  Future<Map<String, dynamic>> previewLeadSegment(
    Map<String, dynamic> rules,
  ) async {
    final data = await _apiClient.post(
      ApiEndpoints.adminLeadSegmentPreview,
      data: {'rules': rules},
    );
    return asMap(data);
  }

  Future<void> createLeadSegment(Map<String, dynamic> payload) =>
      _apiClient.post(ApiEndpoints.adminLeadSegments, data: payload);

  Future<void> updateLeadSegment(int id, Map<String, dynamic> payload) =>
      _apiClient.put(ApiEndpoints.adminLeadSegment(id), data: payload);

  Future<void> deleteLeadSegment(int id) =>
      _apiClient.delete(ApiEndpoints.adminLeadSegment(id));

  // Customers
  Future<List<CustomerModel>> getCustomers() async {
    final data = await _apiClient.get(ApiEndpoints.adminCustomers);
    return extractMapList(
      data,
      keys: const ['customers', 'items', 'data'],
    ).map(CustomerModel.fromJson).toList();
  }

  Future<CustomerModel> getCustomer(int id) async {
    final data = await _apiClient.get(ApiEndpoints.adminCustomer(id));
    final map = asMap(data);
    return CustomerModel.fromJson(
      map['customer'] is Map ? asMap(map['customer']) : map,
    );
  }

  Future<void> createCustomer({
    required String name,
    String? companyName,
    String? email,
    String? phone,
    String? address,
    String? industry,
    double? mrr,
    List<String>? brands,
    String? designatedPerson,
    String? status,
    String? projectName,
    List<int>? serviceIds,
    double? dealValue,
    double? paymentBookedNow,
  }) =>
      _apiClient.post(
        ApiEndpoints.adminCustomers,
        data: {
          'name': name,
          if (companyName != null && companyName.isNotEmpty)
            'company_name': companyName,
          if (email != null && email.isNotEmpty) 'email': email,
          if (phone != null && phone.isNotEmpty) 'phone': phone,
          if (address != null && address.isNotEmpty) 'address': address,
          if (industry != null && industry.isNotEmpty) 'industry': industry,
          if (mrr != null && mrr > 0) ...{
            'mrr': mrr,
            'monthly_mrr': mrr,
          },
          if (brands != null && brands.isNotEmpty) 'brands': brands,
          if (designatedPerson != null && designatedPerson.isNotEmpty)
            'designated_person': designatedPerson,
          if (status != null && status.isNotEmpty) 'status': status,
          if (projectName != null && projectName.isNotEmpty)
            'project_name': projectName,
          if (serviceIds != null && serviceIds.isNotEmpty)
            'service_ids': serviceIds,
          if (dealValue != null && dealValue > 0) 'deal_value': dealValue,
          if (paymentBookedNow != null && paymentBookedNow > 0) ...{
            'payment_booked': paymentBookedNow,
            'payment_booked_now': paymentBookedNow,
          },
        },
      );

  Future<void> updateCustomer(int id, Map<String, dynamic> payload) =>
      _apiClient.put(ApiEndpoints.adminCustomer(id), data: payload);

  Future<void> deleteCustomer(int id) =>
      _apiClient.delete(ApiEndpoints.adminCustomer(id));

  // Projects
  Future<List<ProjectModel>> getProjects() async {
    final data = await _apiClient.get(
      ApiEndpoints.adminProjects,
      queryParameters: const {'per_page': 100},
    );
    return extractMapList(
      data,
      keys: const ['projects', 'items', 'data'],
    ).map(ProjectModel.fromJson).toList();
  }

  Future<ProjectModel> getProject(int id) async {
    final data = await _apiClient.get(ApiEndpoints.adminProject(id));
    final map = asMap(data);
    return ProjectModel.fromJson(
      map['project'] is Map ? asMap(map['project']) : map,
    );
  }

  Future<void> createProject({
    required String name,
    String projectType = 'in_house',
    int? customerId,
    double? dealValue,
    String? department,
    int? leadId,
    String? startDate,
    String? accentColor,
    String? status,
    String? description,
    String? deadline,
  }) =>
      _apiClient.post(
        ApiEndpoints.adminProjects,
        data: {
          'title': name,
          'name': name,
          'project_type': projectType,
          'type': projectType,
          'customer_id': ?customerId,
          if (dealValue != null && dealValue > 0) 'deal_value': dealValue,
          if (department != null && department.isNotEmpty)
            'department': department,
          'lead_id': ?leadId,
          'project_lead_id': ?leadId,
          if (startDate != null && startDate.isNotEmpty)
            'start_date': startDate,
          if (accentColor != null && accentColor.isNotEmpty) ...{
            'accent_color': accentColor,
            'color': accentColor,
          },
          'status': ?status,
          if (description != null && description.isNotEmpty)
            'description': description,
          if (deadline != null && deadline.isNotEmpty) ...{
            'deadline': deadline,
            'due_date': deadline,
          },
        },
      );

  Future<void> updateProject(int id, Map<String, dynamic> payload) =>
      _apiClient.put(ApiEndpoints.adminProject(id), data: payload);

  Future<void> deleteProject(int id) =>
      _apiClient.delete(ApiEndpoints.adminProject(id));

  Future<List<TaskModel>> getProjectTasks(int projectId) async {
    final data = await _apiClient.get(ApiEndpoints.adminProjectTasks(projectId));
    return extractMapList(
      data,
      keys: const ['tasks', 'items', 'data'],
    ).map(TaskModel.fromJson).toList();
  }

  Future<List<ProjectUpdateModel>> getProjectUpdates(int projectId) async {
    final data = await _apiClient.get(ApiEndpoints.adminProjectUpdates(projectId));
    return extractMapList(
      data,
      keys: const ['updates', 'items', 'data'],
    ).map(ProjectUpdateModel.fromJson).toList();
  }

  Future<void> createProjectUpdate(
    int projectId, {
    required String title,
    required String body,
    int? progress,
  }) =>
      _apiClient.post(
        ApiEndpoints.adminProjectUpdates(projectId),
        data: {
          'title': title,
          'body': body,
          'description': body,
          'progress': ?progress,
        },
      );

  Future<void> deleteProjectUpdate(int projectId, int updateId) =>
      _apiClient.delete(ApiEndpoints.adminProjectUpdate(projectId, updateId));

  // Tasks
  Future<List<TaskModel>> getTasks({String? status}) async {
    final data = await _apiClient.get(
      ApiEndpoints.adminTasks,
      queryParameters: {
        'tab': 'all',
        'per_page': 100,
        'status': ?status,
      },
    );
    return extractMapList(
      data,
      keys: const ['tasks', 'items', 'data'],
    ).map(TaskModel.fromJson).toList();
  }

  Future<Map<String, dynamic>> getTasksStats() async {
    final data = await _apiClient.get(ApiEndpoints.adminTasksStats);
    return asMap(data);
  }

  Future<TaskModel> getTask(int id) async {
    final data = await _apiClient.get(ApiEndpoints.adminTask(id));
    final map = asMap(data);
    return TaskModel.fromJson(map['task'] is Map ? asMap(map['task']) : map);
  }

  Future<void> createTask({
    required String title,
    int? projectId,
    int? assigneeId,
    String priority = 'medium',
    String? dueDate,
    String? description,
  }) =>
      _apiClient.post(
        ApiEndpoints.adminTasks,
        data: {
          'title': title,
          'project_id': ?projectId,
          'assigned_to': ?assigneeId,
          'priority': priority,
          if (dueDate != null && dueDate.isNotEmpty) 'due_date': dueDate,
          if (description != null && description.isNotEmpty)
            'description': description,
        },
      );

  Future<void> updateTask(int id, Map<String, dynamic> payload) =>
      _apiClient.put(ApiEndpoints.adminTask(id), data: payload);

  Future<void> deleteTask(int id) =>
      _apiClient.delete(ApiEndpoints.adminTask(id));

  Future<void> updateTaskStatus(int id, String status) => _apiClient.patch(
        ApiEndpoints.adminTaskStatus(id),
        data: {'status': status},
      );

  Future<void> addTaskComment(int id, String comment) => _apiClient.post(
        ApiEndpoints.adminTaskComments(id),
        data: {'body': comment, 'comment': comment},
      );

  Future<void> createTaskSubtask(int taskId, String title) => _apiClient.post(
        ApiEndpoints.adminTaskSubtasks(taskId),
        data: {'title': title},
      );

  Future<void> toggleTaskSubtask(
    int taskId,
    int subtaskId,
    bool isCompleted,
  ) =>
      _apiClient.patch(
        ApiEndpoints.adminTaskSubtask(taskId, subtaskId),
        data: {'is_completed': isCompleted, 'completed': isCompleted},
      );

  Future<void> deleteTaskSubtask(int taskId, int subtaskId) =>
      _apiClient.delete(ApiEndpoints.adminTaskSubtask(taskId, subtaskId));

  // Invoices
  Future<List<InvoiceModel>> getInvoices() async {
    final data = await _apiClient.get(ApiEndpoints.adminInvoices);
    return extractMapList(
      data,
      keys: const ['invoices', 'items', 'data'],
    ).map(InvoiceModel.fromJson).toList();
  }

  Future<InvoiceModel> getInvoice(int id) async {
    final data = await _apiClient.get(ApiEndpoints.adminInvoice(id));
    final map = asMap(data);
    return InvoiceModel.fromJson(
      map['invoice'] is Map ? asMap(map['invoice']) : map,
    );
  }

  Future<void> createInvoice({
    required int customerId,
    required double total,
    int? projectId,
    String? customerBrand,
    String? issueDate,
    String? dueDate,
    String? paymentTerms,
    String? status,
    String? notes,
    bool isRecurring = false,
    String? recurringFrequency,
    double? subtotal,
    double? taxAmount,
    double? discountAmount,
    List<Map<String, dynamic>>? items,
  }) =>
      _apiClient.post(
        ApiEndpoints.adminInvoices,
        data: {
          'customer_id': customerId,
          if (projectId != null) 'project_id': projectId,
          if (customerBrand != null && customerBrand.isNotEmpty) ...{
            'customer_brand': customerBrand,
            'brand_name': customerBrand,
          },
          'total': total,
          'total_amount': total,
          if (subtotal != null) 'subtotal': subtotal,
          if (taxAmount != null) 'tax_amount': taxAmount,
          if (discountAmount != null) 'discount_amount': discountAmount,
          if (issueDate != null && issueDate.isNotEmpty) ...{
            'invoice_date': issueDate,
            'issue_date': issueDate,
          },
          if (dueDate != null && dueDate.isNotEmpty) 'due_date': dueDate,
          if (paymentTerms != null && paymentTerms.isNotEmpty)
            'payment_terms': paymentTerms,
          if (status != null && status.isNotEmpty) 'status': status,
          if (notes != null && notes.isNotEmpty) 'notes': notes,
          if (isRecurring) ...{
            'is_recurring': true,
            'create_as_recurring': true,
            if (recurringFrequency != null && recurringFrequency.isNotEmpty)
              'frequency': recurringFrequency,
          },
          if (items != null && items.isNotEmpty) 'items': items,
        },
      );

  Future<void> deleteInvoice(int id) =>
      _apiClient.delete(ApiEndpoints.adminInvoice(id));

  Future<void> sendInvoice(int id) =>
      _apiClient.post(ApiEndpoints.adminInvoiceSend(id));

  Future<void> cancelInvoice(int id) =>
      _apiClient.post(ApiEndpoints.adminInvoiceCancel(id));

  Future<void> recordInvoicePayment(
    int id, {
    required double amount,
    String method = 'bank_transfer',
    String? reference,
  }) =>
      _apiClient.post(
        ApiEndpoints.adminInvoicePayments(id),
        data: {
          'amount': amount,
          'method': method,
          'payment_method': method,
          if (reference != null && reference.isNotEmpty) 'reference': reference,
        },
      );

  Future<void> deleteInvoicePayment(int paymentId) =>
      _apiClient.delete(ApiEndpoints.adminInvoicePayment(paymentId));

  Future<Map<String, dynamic>> getInvoiceWhatsappOptions(int id) async {
    final data = await _apiClient.get(ApiEndpoints.adminInvoiceWhatsapp(id));
    return asMap(data);
  }

  Future<void> sendInvoiceWhatsapp(
    int id, {
    String? phone,
    String? caption,
    String? brand,
  }) =>
      _apiClient.post(
        ApiEndpoints.adminInvoiceWhatsapp(id),
        data: {
          if (phone != null && phone.isNotEmpty) 'phone': phone,
          if (caption != null && caption.isNotEmpty) 'caption': caption,
          if (brand != null && brand.isNotEmpty) 'brand': brand,
        },
      );

  Future<List<Map<String, dynamic>>> getRecurringInvoices() async {
    final data = await _apiClient.get(ApiEndpoints.adminRecurringInvoices);
    final map = asMap(data);
    final templates = map['templates'] is Map ? asMap(map['templates']) : map;
    return extractMapList(templates, keys: const ['items', 'templates', 'data']);
  }

  Future<void> toggleRecurringInvoice(int id) =>
      _apiClient.post(ApiEndpoints.adminRecurringInvoiceToggle(id));

  Future<void> generateRecurringInvoice(int id) =>
      _apiClient.post(ApiEndpoints.adminRecurringInvoiceGenerate(id));

  Future<void> deleteRecurringInvoice(int id) =>
      _apiClient.delete(ApiEndpoints.adminRecurringInvoice(id));

  // WhatsApp Admin
  Future<Map<String, dynamic>> getWaStatus() async {
    final data = await _apiClient.get(ApiEndpoints.adminWaStatus);
    return asMap(data);
  }

  Future<void> reconnectWa(String scope) =>
      _apiClient.post(ApiEndpoints.adminWaReconnect, data: {'scope': scope});

  Future<Map<String, dynamic>> getWaQr(String scope) async {
    final data = await _apiClient.get(
      ApiEndpoints.adminWaQr,
      queryParameters: {'scope': scope},
    );
    return asMap(data);
  }

  Future<void> logoutWa(String scope) =>
      _apiClient.post(ApiEndpoints.adminWaLogout, data: {'scope': scope});

  Future<List<Map<String, dynamic>>> getWaConversations({
    String? q,
    String? status,
  }) async {
    final data = await _apiClient.get(
      ApiEndpoints.adminWaConversations,
      queryParameters: {
        if (q != null && q.isNotEmpty) 'q': q,
        if (status != null && status.isNotEmpty) 'status': status,
      },
    );
    return extractMapList(
      data,
      keys: const ['conversations', 'items', 'data'],
    );
  }

  Future<Map<String, dynamic>> getWaConversation(int id) async {
    final data = await _apiClient.get(ApiEndpoints.adminWaConversation(id));
    return asMap(data);
  }

  Future<void> sendWaMessage(int conversationId, String body) =>
      _apiClient.post(
        ApiEndpoints.adminWaConversationMessages(conversationId),
        data: {'body': body},
      );

  Future<List<Map<String, dynamic>>> getWaContacts({String? q}) async {
    final data = await _apiClient.get(
      ApiEndpoints.adminWaContacts,
      queryParameters: {if (q != null && q.isNotEmpty) 'q': q},
    );
    return extractMapList(data, keys: const ['contacts', 'items', 'data']);
  }

  Future<List<Map<String, dynamic>>> getWaTemplates() async {
    final data = await _apiClient.get(ApiEndpoints.adminWaTemplates);
    return extractMapList(data, keys: const ['templates', 'items', 'data']);
  }

  Future<List<Map<String, dynamic>>> getWaCampaigns() async {
    final data = await _apiClient.get(ApiEndpoints.adminWaCampaigns);
    return extractMapList(data, keys: const ['campaigns', 'items', 'data']);
  }

  Future<void> waCampaignAction(int id, String action) =>
      _apiClient.post(ApiEndpoints.adminWaCampaignAction(id, action));

  // Email Marketing Admin
  Future<Map<String, dynamic>> getMarketingDashboard() async {
    final data = await _apiClient.get(ApiEndpoints.adminMarketingDashboard);
    return asMap(data);
  }

  Future<List<Map<String, dynamic>>> getMarketingTemplates() async {
    final data = await _apiClient.get(ApiEndpoints.adminMarketingTemplates);
    return extractMapList(data, keys: const ['templates', 'items', 'data']);
  }

  Future<List<Map<String, dynamic>>> getMarketingCampaigns({
    String? status,
    String? q,
  }) async {
    final data = await _apiClient.get(
      ApiEndpoints.adminMarketingCampaigns,
      queryParameters: {
        if (status != null && status.isNotEmpty) 'status': status,
        if (q != null && q.isNotEmpty) 'q': q,
      },
    );
    return extractMapList(data, keys: const ['campaigns', 'items', 'data']);
  }

  Future<void> marketingCampaignAction(int id, String action) =>
      _apiClient.post(ApiEndpoints.adminMarketingCampaignAction(id, action));

  Future<List<Map<String, dynamic>>> getMarketingSuppressions() async {
    final data = await _apiClient.get(ApiEndpoints.adminMarketingSuppressions);
    return extractMapList(
      data,
      keys: const ['suppressions', 'items', 'data'],
    );
  }

  Future<void> deleteMarketingSuppression(int id) =>
      _apiClient.delete(ApiEndpoints.adminMarketingSuppression(id));

  // Expenses
  Future<List<ExpenseModel>> getExpenses({bool pendingOnly = false}) async {
    final data = await _apiClient.get(
      pendingOnly ? ApiEndpoints.adminExpensesPending : ApiEndpoints.adminExpenses,
    );
    return extractMapList(
      data,
      keys: const ['expenses', 'items', 'data'],
    ).map(ExpenseModel.fromJson).toList();
  }

  Future<Map<String, dynamic>> getExpensesStats() async {
    final data = await _apiClient.get(ApiEndpoints.adminExpensesStats);
    return asMap(data);
  }

  Future<void> createExpense({
    required String title,
    required double amount,
    required String expenseDate,
    int? categoryId,
    String? description,
  }) =>
      _apiClient.post(
        ApiEndpoints.adminExpenses,
        data: {
          'title': title,
          'amount': amount,
          'expense_date': expenseDate,
          'category_id': ?categoryId,
          if (description != null && description.isNotEmpty)
            'description': description,
        },
      );

  Future<void> decideExpense(
    int id, {
    required String decision,
    String? notes,
  }) =>
      _apiClient.post(
        ApiEndpoints.adminExpenseDecide(id),
        data: {
          'decision': decision,
          'status': decision,
          if (notes != null && notes.isNotEmpty) 'notes': notes,
        },
      );

  Future<void> deleteExpense(int id) =>
      _apiClient.delete(ApiEndpoints.adminExpense(id));

  // Content Calendar
  Future<List<ContentPostModel>> getContentPosts() async {
    final data = await _apiClient.get(ApiEndpoints.adminContent);
    return extractMapList(
      data,
      keys: const ['posts', 'content', 'items', 'data'],
    ).map(ContentPostModel.fromJson).toList();
  }

  Future<Map<String, dynamic>> getContentStats() async {
    final data = await _apiClient.get(ApiEndpoints.adminContentStats);
    return asMap(data);
  }

  Future<List<ContentPostModel>> getContentCalendar() async {
    final data = await _apiClient.get(ApiEndpoints.adminContentCalendar);
    return extractMapList(
      data,
      keys: const ['posts', 'events', 'items', 'data'],
    ).map(ContentPostModel.fromJson).toList();
  }

  Future<ContentPostModel> getContentPost(int id) async {
    final data = await _apiClient.get(ApiEndpoints.adminContentPost(id));
    final map = asMap(data);
    return ContentPostModel.fromJson(
      map['post'] is Map ? asMap(map['post']) : map,
    );
  }

  Future<void> createContentPost({
    required String title,
    String? platform,
    String? caption,
    String? scheduledAt,
    int? brandId,
  }) =>
      _apiClient.post(
        ApiEndpoints.adminContent,
        data: {
          'title': title,
          if (platform != null && platform.isNotEmpty) 'platform': platform,
          if (caption != null && caption.isNotEmpty) 'caption': caption,
          if (scheduledAt != null && scheduledAt.isNotEmpty)
            'scheduled_at': scheduledAt,
          'brand_id': ?brandId,
        },
      );

  Future<void> deleteContentPost(int id) =>
      _apiClient.delete(ApiEndpoints.adminContentPost(id));

  Future<void> uploadContentMedia(int postId, PickedFileInfo file) async {
    final form = FormData.fromMap({
      'file': await file.toMultipartFile(),
      'media': await file.toMultipartFile(),
    });
    await _apiClient.postMultipart(
      ApiEndpoints.adminContentMedia(postId),
      formData: form,
    );
  }

  Future<void> deleteContentMedia(int mediaId) =>
      _apiClient.delete(ApiEndpoints.adminContentMediaItem(mediaId));

  Future<void> submitContentForReview(int id) =>
      _apiClient.post(ApiEndpoints.adminContentSubmitReview(id));

  Future<void> reviewContent(
    int id, {
    required String decision,
    String? notes,
  }) =>
      _apiClient.post(
        ApiEndpoints.adminContentReview(id),
        data: {
          'decision': decision,
          'status': decision,
          if (notes != null && notes.isNotEmpty) 'notes': notes,
        },
      );

  Future<void> publishContent(int id) =>
      _apiClient.post(ApiEndpoints.adminContentPublish(id));

  Future<void> failContent(int id, {String? reason}) => _apiClient.post(
        ApiEndpoints.adminContentFail(id),
        data: {if (reason != null && reason.isNotEmpty) 'reason': reason},
      );

  Future<void> rescheduleContent(int id, String scheduledAt) =>
      _apiClient.post(
        ApiEndpoints.adminContentReschedule(id),
        data: {'scheduled_at': scheduledAt},
      );

  Future<Map<String, dynamic>> getTeamTodaySummary() async {
    var present = 0;
    var late = 0;
    var onLeave = 0;
    var pendingLeaves = 0;
    final today = DateTime.now().toIso8601String().split('T').first;

    try {
      final attData = await _apiClient.get(
        ApiEndpoints.adminAttendanceDaily,
        queryParameters: {'date': today},
      );
      final map = asMap(attData);
      final summary = asMap(map['summary'] ?? map['stats'] ?? map['counts']);
      if (summary.isNotEmpty) {
        present = asInt(summary['present']);
        late = asInt(summary['late']);
        onLeave = asInt(summary['on_leave'] ?? summary['leave']);
      } else {
        final rows = extractMapList(
          attData,
          keys: const ['attendance', 'records', 'items', 'staff', 'data'],
        );
        for (final r in rows) {
          final st = asString(r['status']).toLowerCase();
          if (st == 'present' || st == 'checked_in' || st == 'working') {
            present++;
          } else if (st == 'late') {
            late++;
            present++;
          } else if (st == 'on_leave' || st == 'leave') {
            onLeave++;
          }
        }
      }
    } catch (_) {}

    try {
      final leavesData = await _apiClient.get(ApiEndpoints.staffLeavesApprovals);
      final rows = extractMapList(
        leavesData,
        keys: const [
          'approvals',
          'leaves',
          'requests',
          'leave_requests',
          'items',
          'data',
        ],
      );
      for (final r in rows) {
        final st = asString(r['status']).toLowerCase();
        if (st == 'pending') pendingLeaves++;
      }
    } catch (_) {}

    return {
      'present': present,
      'late': late,
      'on_leave': onLeave,
      'pending_leaves': pendingLeaves,
    };
  }
}

