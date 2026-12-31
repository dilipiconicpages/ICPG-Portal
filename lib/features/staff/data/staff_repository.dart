import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/network/api_response.dart';
import '../../../core/widgets/file_helpers.dart';
import '../../admin/domain/admin_models.dart';
import '../domain/staff_models.dart';

final staffRepositoryProvider = Provider<StaffRepository>(
  (ref) => StaffRepository(ref.watch(apiClientProvider)),
);

class StaffLeavesBundle {
  const StaffLeavesBundle({
    required this.balances,
    required this.leaveTypes,
    required this.leaves,
  });

  final List<LeaveTypeModel> balances;
  final List<LeaveTypeModel> leaveTypes;
  final List<LeaveModel> leaves;
}

class StaffRepository {
  StaffRepository(this._apiClient);

  final ApiClient _apiClient;

  Future<StaffDashboardData> getDashboard() async {
    final data = await _apiClient.get(ApiEndpoints.staffDashboard);
    return StaffDashboardData.fromJson(asMap(data));
  }

  Future<Map<String, dynamic>> getDashboardBreakdown() async {
    final data = await _apiClient.get(ApiEndpoints.staffDashboardBreakdown);
    return asMap(data);
  }

  // Attendance
  Future<AttendanceStatus> getAttendanceStatus() async {
    final data = await _apiClient.get(ApiEndpoints.staffAttendanceStatus);
    return AttendanceStatus.fromJson(asMap(data));
  }

  Future<AttendanceStatus> punchIn({String? notes}) async {
    final data = await _apiClient.post(
      ApiEndpoints.staffAttendancePunchIn,
      data: {if (notes != null && notes.isNotEmpty) 'notes': notes},
    );
    return AttendanceStatus.fromJson(asMap(data));
  }

  Future<AttendanceStatus> punchOut({String? notes}) async {
    final data = await _apiClient.post(
      ApiEndpoints.staffAttendancePunchOut,
      data: {if (notes != null && notes.isNotEmpty) 'notes': notes},
    );
    return AttendanceStatus.fromJson(asMap(data));
  }

  Future<void> sendAttendanceHeartbeat() async {
    await _apiClient.post(ApiEndpoints.staffAttendanceHeartbeat);
  }

  Future<List<AttendanceRecord>> getAttendanceHistory({
    required int year,
    required int month,
  }) async {
    final data = await _apiClient.get(
      ApiEndpoints.staffAttendanceHistory,
      queryParameters: {'year': year, 'month': month},
    );
    return extractMapList(
      data,
      keys: const ['history', 'records', 'items', 'data'],
    ).map(AttendanceRecord.fromJson).toList();
  }

  Future<Map<String, dynamic>> getAdminAttendanceDaily({
    String? date,
    String? search,
    String? department,
    String? status,
  }) async {
    final data = await _apiClient.get(
      ApiEndpoints.adminAttendanceDaily,
      queryParameters: {
        if (date != null && date.isNotEmpty) 'date': date,
        if (search != null && search.isNotEmpty) 'search': search,
        if (department != null && department.isNotEmpty)
          'department': department,
        if (status != null && status.isNotEmpty) 'status': status,
      },
    );
    return asMap(data);
  }

  Future<Map<String, dynamic>> getAdminAttendanceMonthly({
    required int year,
    required int month,
  }) async {
    final data = await _apiClient.get(
      ApiEndpoints.adminAttendanceMonthly,
      queryParameters: {'year': year, 'month': month},
    );
    return asMap(data);
  }

  Future<List<Map<String, dynamic>>> getAdminLeaveBalances() async {
    final data = await _apiClient.get(ApiEndpoints.adminLeaveBalances);
    return extractMapList(
      data,
      keys: const ['balances', 'leaves', 'employees', 'data', 'items'],
    );
  }

  // Leaves
  Future<StaffLeavesBundle> getLeaves() async {
    final raw = await _apiClient.get(ApiEndpoints.staffLeaves);
    final map = asMap(raw);
    final balances = asMapList(map['balances'] ?? map['leave_balances'])
        .map(LeaveTypeModel.fromJson)
        .toList();
    final types = asMapList(map['leave_types'] ?? map['types'])
        .map(LeaveTypeModel.fromJson)
        .toList();
    final leaves = extractMapList(
      raw,
      keys: const [
        'leaves',
        'my_leaves',
        'leave_requests',
        'requests',
        'applications',
        'history',
        'items',
        'data',
      ],
    ).map(LeaveModel.fromJson).toList();

    return StaffLeavesBundle(
      balances: balances,
      leaveTypes: types.isNotEmpty ? types : balances,
      leaves: leaves,
    );
  }

  Future<void> applyLeave({
    int? leaveTypeId,
    required String startDate,
    required String endDate,
    required bool isHalfDay,
    String? halfDaySession,
    required String reason,
  }) async {
    await _apiClient.post(
      ApiEndpoints.staffLeaves,
      data: {
        'leave_type_id': ?leaveTypeId,
        'start_date': startDate,
        'end_date': endDate,
        'is_half_day': isHalfDay,
        if (isHalfDay && halfDaySession != null)
          'half_day_session': halfDaySession,
        'reason': reason,
      },
    );
  }

  Future<List<LeaveModel>> getLeaveApprovals() async {
    final data = await _apiClient.get(ApiEndpoints.staffLeavesApprovals);
    return extractMapList(
      data,
      keys: const [
        'approvals',
        'leaves',
        'requests',
        'leave_requests',
        'items',
        'data',
      ],
    ).map(LeaveModel.fromJson).toList();
  }

  Future<void> approveLeave(int id) =>
      _apiClient.post(ApiEndpoints.staffLeaveApprove(id));

  Future<void> rejectLeave(int id, {String? reason}) => _apiClient.post(
        ApiEndpoints.staffLeaveReject(id),
        data: {if (reason != null && reason.isNotEmpty) 'reason': reason},
      );

  // Expenses
  Future<List<ExpenseModel>> getExpenses() async {
    final data = await _apiClient.get(ApiEndpoints.staffExpenses);
    return extractMapList(
      data,
      keys: const ['expenses', 'items', 'data'],
    ).map(ExpenseModel.fromJson).toList();
  }

  Future<void> createExpense({
    required String title,
    required double amount,
    required String expenseDate,
    int? categoryId,
    String? description,
    PickedFileInfo? receipt,
  }) async {
    if (receipt != null) {
      final form = FormData.fromMap({
        'title': title,
        'amount': amount,
        'category_id': ?categoryId,
        'expense_date': expenseDate,
        if (description != null && description.isNotEmpty)
          'description': description,
        'receipt': await receipt.toMultipartFile(),
      });
      await _apiClient.postMultipart(ApiEndpoints.staffExpenses, formData: form);
    } else {
      await _apiClient.post(
        ApiEndpoints.staffExpenses,
        data: {
          'title': title,
          'amount': amount,
          'category_id': ?categoryId,
          'expense_date': expenseDate,
          if (description != null && description.isNotEmpty)
            'description': description,
        },
      );
    }
  }

  Future<void> deleteExpense(int id) =>
      _apiClient.delete(ApiEndpoints.staffExpense(id));

  // Projects & Updates
  Future<List<ProjectModel>> getProjects() async {
    final data = await _apiClient.get(ApiEndpoints.staffProjects);
    return extractMapList(
      data,
      keys: const ['projects', 'items', 'data'],
    ).map(ProjectModel.fromJson).toList();
  }

  Future<ProjectModel> getProject(int id) async {
    final data = await _apiClient.get(ApiEndpoints.staffProject(id));
    final map = asMap(data);
    return ProjectModel.fromJson(
      map['project'] is Map ? asMap(map['project']) : map,
    );
  }

  Future<List<ProjectUpdateModel>> getProjectUpdates(int projectId) async {
    final data = await _apiClient.get(ApiEndpoints.staffProjectUpdates(projectId));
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
  }) async {
    await _apiClient.post(
      ApiEndpoints.staffProjectUpdates(projectId),
      data: {
        'title': title,
        'body': body,
        'description': body,
        'progress': ?progress,
      },
    );
  }

  Future<void> deleteProjectUpdate(int projectId, int updateId) =>
      _apiClient.delete(ApiEndpoints.staffProjectUpdate(projectId, updateId));

  // Tasks
  Future<List<TaskModel>> getTasks({String? status, String? view}) async {
    final data = await _apiClient.get(
      ApiEndpoints.staffTasks,
      queryParameters: {
        'status': ?status,
        'view': ?view,
        'per_page': 100,
      },
    );
    return extractMapList(
      data,
      keys: const ['tasks', 'items', 'data'],
    ).map(TaskModel.fromJson).toList();
  }

  Future<Map<String, dynamic>> getTasksStats() async {
    final data = await _apiClient.get(ApiEndpoints.staffTasksStats);
    return asMap(data);
  }

  Future<TaskModel> getTask(int id) async {
    final data = await _apiClient.get(ApiEndpoints.staffTask(id));
    final map = asMap(data);
    return TaskModel.fromJson(map['task'] is Map ? asMap(map['task']) : map);
  }

  Future<void> updateTask(int id, Map<String, dynamic> data) =>
      _apiClient.put('${ApiEndpoints.staffTasks}/$id', data: data);

  Future<void> deleteTask(int id) =>
      _apiClient.delete(ApiEndpoints.staffTask(id));

  Future<List<TeamMemberModel>> getTaskDelegates() async {
    final res = await _apiClient.get(ApiEndpoints.staffTaskDelegates);
    return extractMapList(
      res,
      keys: const ['delegates', 'team', 'members', 'staff', 'users', 'items', 'data'],
    ).map(TeamMemberModel.fromJson).toList();
  }

  Future<void> delegateTask(int id, int assigneeId) => _apiClient.post(
        ApiEndpoints.staffTaskDelegate(id),
        data: {'assigned_to': assigneeId, 'assignee_id': assigneeId},
      );

  Future<void> updateTaskStatus(int id, String status) => _apiClient.patch(
        ApiEndpoints.staffTaskStatus(id),
        data: {'status': status},
      );

  Future<void> addTaskComment(int id, String comment) => _apiClient.post(
        ApiEndpoints.staffTaskComments(id),
        data: {'body': comment, 'comment': comment},
      );

  Future<void> updateTaskComment(int taskId, int commentId, String comment) =>
      _apiClient.put(
        ApiEndpoints.staffTaskComment(taskId, commentId),
        data: {'body': comment, 'comment': comment},
      );

  Future<void> deleteTaskComment(int taskId, int commentId) =>
      _apiClient.delete(ApiEndpoints.staffTaskComment(taskId, commentId));

  Future<void> createTaskSubtask(int taskId, String title) => _apiClient.post(
        ApiEndpoints.staffTaskSubtasks(taskId),
        data: {'title': title},
      );

  Future<void> toggleTaskSubtask(
    int taskId,
    int subtaskId,
    bool isCompleted,
  ) =>
      _apiClient.patch(
        ApiEndpoints.staffTaskSubtask(taskId, subtaskId),
        data: {'is_completed': isCompleted, 'completed': isCompleted},
      );

  Future<void> deleteTaskSubtask(int taskId, int subtaskId) =>
      _apiClient.delete(ApiEndpoints.staffTaskSubtask(taskId, subtaskId));

  // Sales & Leads
  Future<List<LeadModel>> getLeads({String? status}) async {
    final data = await _apiClient.get(
      ApiEndpoints.staffLeads,
      queryParameters: {'status': ?status},
    );
    return extractMapList(
      data,
      keys: const ['leads', 'items', 'data'],
    ).map(LeadModel.fromJson).toList();
  }

  Future<void> createLead({
    required String name,
    String? email,
    String? phone,
    String? company,
    String? source,
  }) async {
    await _apiClient.post(
      ApiEndpoints.staffLeads,
      data: {
        'name': name,
        if (email != null && email.isNotEmpty) 'email': email,
        if (phone != null && phone.isNotEmpty) 'phone': phone,
        if (company != null && company.isNotEmpty) 'company': company,
        if (source != null && source.isNotEmpty) 'source': source,
      },
    );
  }

  Future<LeadModel> getLead(int id) async {
    final data = await _apiClient.get(ApiEndpoints.staffLead(id));
    final map = asMap(data);
    return LeadModel.fromJson(map['lead'] is Map ? asMap(map['lead']) : map);
  }

  Future<void> updateLeadStatus(int id, String status) => _apiClient.patch(
        ApiEndpoints.staffLeadStatus(id),
        data: {'status': status},
      );

  Future<void> addLeadNote(int id, String note) => _apiClient.post(
        ApiEndpoints.staffLeadNotes(id),
        data: {'note': note, 'body': note},
      );

  Future<void> scheduleLeadFollowup(
    int id, {
    required String title,
    required String scheduledAt,
    String? notes,
  }) async {
    await _apiClient.post(
      ApiEndpoints.staffLeadFollowups(id),
      data: {
        'title': title,
        'scheduled_at': scheduledAt,
        if (notes != null && notes.isNotEmpty) 'notes': notes,
      },
    );
  }

  Future<void> completeLeadFollowup(int leadId, int followupId) =>
      _apiClient.post(ApiEndpoints.staffLeadFollowupComplete(leadId, followupId));

  Future<List<FollowupModel>> getFollowupsCalendar() async {
    final data = await _apiClient.get(ApiEndpoints.staffFollowupsCalendar);
    return extractMapList(
      data,
      keys: const ['followups', 'events', 'items', 'data'],
    ).map(FollowupModel.fromJson).toList();
  }

  Future<Map<String, dynamic>> getSalesTracking() async {
    final data = await _apiClient.get(ApiEndpoints.staffSalesTracking);
    return asMap(data);
  }

  // Team
  Future<List<TeamMemberModel>> getTeam() async {
    final data = await _apiClient.get(ApiEndpoints.staffTeam);
    return extractMapList(
      data,
      keys: const ['team', 'members', 'staff', 'users', 'items', 'data'],
    ).map(TeamMemberModel.fromJson).toList();
  }

  Future<TeamMemberModel> getTeamMember(int id) async {
    final data = await _apiClient.get(ApiEndpoints.staffTeamMember(id));
    final map = asMap(data);
    final inner = map['member'] ?? map['staff'] ?? map['employee'] ?? map['user'];
    return TeamMemberModel.fromJson(
      inner is Map ? asMap(inner) : map,
    );
  }

  // Team Chat (1-to-1)
  Future<List<TeamChatThreadModel>> getTeamChatThreads() async {
    final data = await _apiClient.get(ApiEndpoints.staffTeamChat);
    return extractMapList(
      data,
      keys: const ['threads', 'conversations', 'users', 'items', 'data'],
    ).map(TeamChatThreadModel.fromJson).toList();
  }

  Future<List<TeamChatMessageModel>> getTeamChatMessages(
    int userId, {
    int? currentUserId,
  }) async {
    final data = await _apiClient.get(ApiEndpoints.staffTeamChatThread(userId));
    return extractMapList(
      data,
      keys: const ['messages', 'items', 'data'],
    )
        .map((m) => TeamChatMessageModel.fromJson(m, currentUserId: currentUserId))
        .toList();
  }

  Future<void> sendTeamChatMessage(int userId, String body) =>
      _apiClient.post(
        ApiEndpoints.staffTeamChatMessages(userId),
        data: {'body': body, 'message': body},
      );

  // Internal Tickets
  Future<List<TicketModel>> getTickets() async {
    final data = await _apiClient.get(ApiEndpoints.staffTickets);
    return extractMapList(
      data,
      keys: const ['tickets', 'items', 'data'],
    ).map(TicketModel.fromJson).toList();
  }

  Future<TicketModel> getTicket(int id) async {
    final data = await _apiClient.get(ApiEndpoints.staffTicket(id));
    final map = asMap(data);
    return TicketModel.fromJson(
      map['ticket'] is Map ? asMap(map['ticket']) : map,
    );
  }

  Future<void> createTicket({
    required String subject,
    required String description,
    String priority = 'medium',
  }) =>
      _apiClient.post(
        ApiEndpoints.staffTickets,
        data: {
          'subject': subject,
          'title': subject,
          'description': description,
          'priority': priority,
        },
      );

  Future<void> replyTicket(int id, String message) => _apiClient.post(
        ApiEndpoints.staffTicketReply(id),
        data: {'message': message, 'body': message},
      );

  Future<void> resolveTicket(int id) =>
      _apiClient.post(ApiEndpoints.staffTicketResolve(id));

  Future<void> deleteTicket(int id) =>
      _apiClient.delete(ApiEndpoints.staffTicket(id));

  // Content Calendar (Marketing Staff)
  Future<List<ContentPostModel>> getContentPosts() async {
    final data = await _apiClient.get(ApiEndpoints.staffContent);
    return extractMapList(
      data,
      keys: const ['posts', 'content', 'items', 'data'],
    ).map(ContentPostModel.fromJson).toList();
  }

  Future<ContentPostModel> getContentPost(int id) async {
    final data = await _apiClient.get(ApiEndpoints.staffContentPost(id));
    final map = asMap(data);
    return ContentPostModel.fromJson(
      map['post'] is Map ? asMap(map['post']) : map,
    );
  }

  Future<void> submitContentForReview(int id) =>
      _apiClient.post(ApiEndpoints.staffContentSubmitReview(id));

  Future<void> uploadContentMedia(int postId, PickedFileInfo file) async {
    final form = FormData.fromMap({
      'file': await file.toMultipartFile(),
      'media': await file.toMultipartFile(),
    });
    await _apiClient.postMultipart(
      ApiEndpoints.staffContentMedia(postId),
      formData: form,
    );
  }

  // WhatsApp
  Future<List<WhatsappConversationModel>> getWhatsappConversations() async {
    final data = await _apiClient.get(ApiEndpoints.staffWhatsappConversations);
    return extractMapList(
      data,
      keys: const ['conversations', 'items', 'data'],
    ).map(WhatsappConversationModel.fromJson).toList();
  }

  Future<WhatsappConversationModel> getWhatsappConversation(int id) async {
    final data = await _apiClient.get(ApiEndpoints.staffWhatsappConversation(id));
    final map = asMap(data);
    return WhatsappConversationModel.fromJson(
      map['conversation'] is Map ? asMap(map['conversation']) : map,
    );
  }

  Future<void> sendWhatsappMessage(int conversationId, String body) =>
      _apiClient.post(
        ApiEndpoints.staffWhatsappMessages(conversationId),
        data: {'body': body, 'message': body},
      );

  Future<void> sendWhatsappMedia(
    int conversationId, {
    required PickedFileInfo file,
    String? caption,
  }) async {
    final form = FormData.fromMap({
      'file': await file.toMultipartFile(),
      'media': await file.toMultipartFile(),
      if (caption != null && caption.isNotEmpty) 'caption': caption,
    });
    await _apiClient.postMultipart(
      ApiEndpoints.staffWhatsappMedia(conversationId),
      formData: form,
    );
  }
}

