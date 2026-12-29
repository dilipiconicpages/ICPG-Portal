import '../../../core/network/api_response.dart';

class KpiMetric {
  const KpiMetric({
    required this.label,
    required this.value,
    this.subtitle,
  });

  final String label;
  final String value;
  final String? subtitle;
}

class StaffDashboardData {
  const StaffDashboardData({
    required this.raw,
    required this.kpis,
    this.recentTasks = const [],
    this.recentProjects = const [],
    this.upcomingFollowups = const [],
  });

  final Map<String, dynamic> raw;
  final List<KpiMetric> kpis;
  final List<Map<String, dynamic>> recentTasks;
  final List<Map<String, dynamic>> recentProjects;
  final List<Map<String, dynamic>> upcomingFollowups;

  factory StaffDashboardData.fromJson(Map<String, dynamic> json) {
    final kpis = <KpiMetric>[];
    final summary = asMap(json['summary'] ?? json['kpis'] ?? json['stats'] ?? json);

    summary.forEach((key, value) {
      if (value is num || value is String) {
        final label = key
            .replaceAll('_', ' ')
            .split(' ')
            .where((w) => w.isNotEmpty)
            .map((w) => w[0].toUpperCase() + w.substring(1))
            .join(' ');
        kpis.add(KpiMetric(label: label, value: value.toString()));
      }
    });

    return StaffDashboardData(
      raw: json,
      kpis: kpis.take(8).toList(),
      recentTasks: asMapList(json['recent_tasks'] ?? json['tasks']),
      recentProjects: asMapList(json['recent_projects'] ?? json['projects']),
      upcomingFollowups: asMapList(
        json['upcoming_followups'] ?? json['followups'],
      ),
    );
  }
}

class AttendanceStatus {
  const AttendanceStatus({
    required this.isPunchedIn,
    required this.isPunchedOut,
    this.punchInAt,
    this.punchOutAt,
    this.workedMinutes = 0,
    this.statusLabel,
    this.notes,
  });

  final bool isPunchedIn;
  final bool isPunchedOut;
  final String? punchInAt;
  final String? punchOutAt;
  final int workedMinutes;
  final String? statusLabel;
  final String? notes;

  factory AttendanceStatus.fromJson(Map<String, dynamic> json) {
    final today = asMap(
      json['shift'] ?? json['today'] ?? json['attendance'] ?? json,
    );
    final punchIn = asNullableString(
      today['check_in'] ??
          today['punch_in_at'] ??
          today['punch_in'] ??
          today['punch_in_time'] ??
          today['check_in_at'] ??
          today['clock_in'] ??
          today['in_time'] ??
          json['punch_in_at'] ??
          json['punch_in'],
    );
    final punchOut = asNullableString(
      today['check_out'] ??
          today['punch_out_at'] ??
          today['punch_out'] ??
          today['punch_out_time'] ??
          today['check_out_at'] ??
          today['clock_out'] ??
          today['out_time'] ??
          json['punch_out_at'] ??
          json['punch_out'],
    );
    final stateStr = asString(today['state'] ?? json['state']).toLowerCase();
    final statusStr = asString(today['status'] ?? json['status']).toLowerCase();
    final rawPunchedIn = json['is_punched_in'] ??
        json['punched_in'] ??
        json['checked_in'] ??
        today['is_punched_in'] ??
        today['punched_in'];
    final rawPunchedOut = json['is_punched_out'] ??
        json['punched_out'] ??
        json['checked_out'] ??
        today['is_punched_out'] ??
        today['punched_out'];

    final punchedIn = rawPunchedIn != null
        ? asBool(rawPunchedIn)
        : (stateStr == 'in' ||
            statusStr == 'punched_in' ||
            statusStr == 'checked_in' ||
            statusStr == 'active' ||
            (punchIn != null && punchOut == null));
    final punchedOut = rawPunchedOut != null
        ? asBool(rawPunchedOut)
        : (stateStr == 'out' ||
            statusStr == 'punched_out' ||
            statusStr == 'completed' ||
            (punchIn != null && punchOut != null));

    return AttendanceStatus(
      isPunchedIn: punchedIn,
      isPunchedOut: punchedOut,
      punchInAt: punchIn,
      punchOutAt: punchOut,
      workedMinutes: asInt(
        today['worked_minutes'] ?? today['total_minutes'] ?? json['worked_minutes'],
      ),
      statusLabel: asNullableString(today['status'] ?? json['status']),
      notes: asNullableString(today['notes']),
    );
  }
}

class AttendanceRecord {
  const AttendanceRecord({
    required this.id,
    required this.date,
    required this.status,
    this.punchInAt,
    this.punchOutAt,
    this.workedHours,
    this.notes,
  });

  final int id;
  final String date;
  final String status;
  final String? punchInAt;
  final String? punchOutAt;
  final String? workedHours;
  final String? notes;

  factory AttendanceRecord.fromJson(Map<String, dynamic> json) {
    return AttendanceRecord(
      id: asInt(json['id']),
      date: asString(json['date'] ?? json['attendance_date'] ?? json['created_at']),
      status: asString(json['status'], fallback: 'present'),
      punchInAt: asNullableString(
        json['check_in'] ??
            json['punch_in_at'] ??
            json['punch_in'] ??
            json['check_in_at'] ??
            json['clock_in'],
      ),
      punchOutAt: asNullableString(
        json['check_out'] ??
            json['punch_out_at'] ??
            json['punch_out'] ??
            json['check_out_at'] ??
            json['clock_out'],
      ),
      workedHours: asNullableString(
        json['worked_hours'] ?? json['duration'] ?? json['hours'],
      ),
      notes: asNullableString(json['notes']),
    );
  }
}

class LeaveTypeModel {
  const LeaveTypeModel({
    required this.id,
    required this.name,
    this.balance,
  });

  final int id;
  final String name;
  final double? balance;

  factory LeaveTypeModel.fromJson(Map<String, dynamic> json) {
    final nestedType = asMap(json['leave_type']);
    return LeaveTypeModel(
      id: asInt(json['id'] ?? json['leave_type_id'] ?? nestedType['id']),
      name: asString(
        nestedType['name'] ??
            json['name'] ??
            json['leave_type_name'] ??
            json['title'] ??
            json['type'] ??
            json['code'],
        fallback: 'Leave',
      ),
      balance: json['remaining_days'] != null ||
              json['balance'] != null ||
              json['remaining'] != null ||
              json['available_days'] != null
          ? asDouble(
              json['remaining_days'] ??
                  json['remaining'] ??
                  json['balance'] ??
                  json['available_days'],
            )
          : null,
    );
  }
}

class LeaveModel {
  const LeaveModel({
    required this.id,
    required this.typeName,
    required this.startDate,
    required this.endDate,
    required this.status,
    this.days = 1,
    this.isHalfDay = false,
    this.halfDaySession,
    this.reason,
    this.employeeName,
    this.employeeAvatar,
    this.rejectionReason,
  });

  final int id;
  final String typeName;
  final String startDate;
  final String endDate;
  final String status;
  final double days;
  final bool isHalfDay;
  final String? halfDaySession;
  final String? reason;
  final String? employeeName;
  final String? employeeAvatar;
  final String? rejectionReason;

  factory LeaveModel.fromJson(Map<String, dynamic> json) {
    final leaveType = asMap(json['leave_type']);
    final user = asMap(json['user'] ?? json['staff'] ?? json['employee']);
    return LeaveModel(
      id: asInt(json['id']),
      typeName: asString(
        leaveType['name'] ?? json['leave_type_name'] ?? json['type'],
        fallback: 'Leave',
      ),
      startDate: asString(json['start_date'] ?? json['from_date']),
      endDate: asString(json['end_date'] ?? json['to_date'] ?? json['start_date']),
      status: asString(json['status'], fallback: 'pending'),
      days: asDouble(json['days'] ?? json['total_days'], fallback: 1),
      isHalfDay: asBool(json['is_half_day']),
      halfDaySession: asNullableString(
        json['half_day_session'] ?? json['half_day_type'],
      ),
      reason: asNullableString(json['reason'] ?? json['notes']),
      employeeName: asNullableString(user['name'] ?? json['employee_name']),
      employeeAvatar: asNullableString(
        user['avatar_url'] ?? user['avatar'] ?? json['employee_avatar'],
      ),
      rejectionReason: asNullableString(
        json['rejection_reason'] ?? json['decision_notes'],
      ),
    );
  }
}

class ExpenseModel {
  const ExpenseModel({
    required this.id,
    required this.title,
    required this.amount,
    required this.status,
    this.categoryName,
    this.expenseDate,
    this.description,
    this.receiptUrl,
    this.staffName,
  });

  final int id;
  final String title;
  final double amount;
  final String status;
  final String? categoryName;
  final String? expenseDate;
  final String? description;
  final String? receiptUrl;
  final String? staffName;

  factory ExpenseModel.fromJson(Map<String, dynamic> json) {
    final category = asMap(json['category'] ?? json['expense_category']);
    final user = asMap(json['user'] ?? json['staff']);
    return ExpenseModel(
      id: asInt(json['id']),
      title: asString(
        json['title'] ?? json['description'] ?? category['name'],
        fallback: 'Expense',
      ),
      amount: asDouble(json['amount']),
      status: asString(json['status'], fallback: 'pending'),
      categoryName: asNullableString(
        category['name'] ?? json['category_name'],
      ),
      expenseDate: asNullableString(
        json['expense_date'] ?? json['date'] ?? json['created_at'],
      ),
      description: asNullableString(json['description'] ?? json['notes']),
      receiptUrl: asNullableString(
        json['receipt_url'] ?? json['receipt'] ?? json['attachment_url'],
      ),
      staffName: asNullableString(user['name'] ?? json['staff_name']),
    );
  }
}

class ProjectUpdateModel {
  const ProjectUpdateModel({
    required this.id,
    required this.title,
    required this.body,
    this.authorName,
    this.createdAt,
    this.progress,
  });

  final int id;
  final String title;
  final String body;
  final String? authorName;
  final String? createdAt;
  final int? progress;

  factory ProjectUpdateModel.fromJson(Map<String, dynamic> json) {
    final author = asMap(json['author'] ?? json['user'] ?? json['created_by']);
    return ProjectUpdateModel(
      id: asInt(json['id']),
      title: asString(json['title'] ?? json['type'], fallback: 'Progress Update'),
      body: asString(json['body'] ?? json['description'] ?? json['content'] ?? json['notes']),
      authorName: asNullableString(author['name'] ?? json['author_name']),
      createdAt: asNullableString(json['created_at']),
      progress: asNullableInt(json['progress'] ?? json['progress_percent']),
    );
  }
}

class ProjectModel {
  const ProjectModel({
    required this.id,
    required this.name,
    required this.status,
    this.description,
    this.customerName,
    this.progress = 0,
    this.deadline,
    this.startDate,
    this.department,
    this.tasksTotal = 0,
    this.tasksCompleted = 0,
    this.updates = const [],
    this.tasks = const [],
  });

  final int id;
  final String name;
  final String status;
  final String? description;
  final String? customerName;
  final int progress;
  final String? deadline;
  final String? startDate;
  final String? department;
  final int tasksTotal;
  final int tasksCompleted;
  final List<ProjectUpdateModel> updates;
  final List<TaskModel> tasks;

  factory ProjectModel.fromJson(Map<String, dynamic> json) {
    final customer = asMap(json['customer'] ?? json['client']);
    return ProjectModel(
      id: asInt(json['id']),
      name: asString(json['name'] ?? json['title'], fallback: 'Project'),
      status: asString(json['status'], fallback: 'active'),
      description: asNullableString(json['description']),
      customerName: asNullableString(
        customer['name'] ??
            customer['company_name'] ??
            json['customer_name'] ??
            json['client_name'],
      ),
      department: asNullableString(json['department']),
      tasksTotal: asInt(json['tasks_total']),
      tasksCompleted: asInt(json['tasks_completed']),
      progress: asInt(json['progress'] ?? json['progress_percent']),
      deadline: asNullableString(json['deadline'] ?? json['due_date'] ?? json['end_date']),
      startDate: asNullableString(json['start_date']),
      updates: asMapList(json['updates']).map(ProjectUpdateModel.fromJson).toList(),
      tasks: asMapList(json['tasks']).map(TaskModel.fromJson).toList(),
    );
  }
}

class TaskSubtaskModel {
  const TaskSubtaskModel({
    required this.id,
    required this.title,
    this.isCompleted = false,
  });

  final int id;
  final String title;
  final bool isCompleted;

  factory TaskSubtaskModel.fromJson(Map<String, dynamic> json) {
    return TaskSubtaskModel(
      id: asInt(json['id']),
      title: asString(json['title'] ?? json['name'], fallback: 'Subtask'),
      isCompleted: asBool(
        json['is_completed'] ?? json['completed'] ?? (json['status'] == 'done'),
      ),
    );
  }
}

class TaskCommentModel {
  const TaskCommentModel({
    required this.id,
    required this.body,
    this.authorName,
    this.createdAt,
  });

  final int id;
  final String body;
  final String? authorName;
  final String? createdAt;

  factory TaskCommentModel.fromJson(Map<String, dynamic> json) {
    final author = asMap(json['user'] ?? json['author']);
    return TaskCommentModel(
      id: asInt(json['id']),
      body: asString(json['body'] ?? json['comment'] ?? json['message']),
      authorName: asNullableString(author['name'] ?? json['author_name']),
      createdAt: asNullableString(json['created_at']),
    );
  }
}

class TaskModel {
  const TaskModel({
    required this.id,
    required this.title,
    required this.status,
    this.priority = 'medium',
    this.description,
    this.dueDate,
    this.projectName,
    this.assigneeName,
    this.assigneeAvatar,
    this.assigneeDesignation,
    this.creatorId,
    this.creatorName,
    this.creatorRole,
    this.canDelete,
    this.department,
    this.reviewStatus,
    this.completedAt,
    this.updatedAt,
    this.comments = const [],
    this.subtasks = const [],
  });

  final int id;
  final String title;
  final String status;
  final String priority;
  final String? description;
  final String? dueDate;
  final String? projectName;
  final String? assigneeName;
  final String? assigneeAvatar;
  final String? assigneeDesignation;
  final int? creatorId;
  final String? creatorName;
  final String? creatorRole;
  final bool? canDelete;
  final String? department;
  final String? reviewStatus;
  final String? completedAt;
  final String? updatedAt;
  final List<TaskCommentModel> comments;
  final List<TaskSubtaskModel> subtasks;

  factory TaskModel.fromJson(Map<String, dynamic> json) {
    final project = asMap(json['project']);
    final assignee = asMap(json['assignee'] ?? json['assigned_to'] ?? json['user']);
    final creator = asMap(json['creator'] ?? json['created_by']);
    final rawCreatorId = asInt(
      creator['id'] ??
          json['created_by_id'] ??
          (json['created_by'] is num ? json['created_by'] : null),
    );
    return TaskModel(
      id: asInt(json['id']),
      title: asString(json['title'] ?? json['name'], fallback: 'Task'),
      status: asString(json['status'], fallback: 'todo'),
      priority: asString(json['priority'], fallback: 'medium'),
      description: asNullableString(json['description']),
      dueDate: asNullableString(json['due_date'] ?? json['deadline']),
      projectName: asNullableString(
        project['name'] ??
            project['title'] ??
            json['project_name'] ??
            json['project_title'] ??
            (json['project'] is String ? json['project'] : null),
      ),
      assigneeName: asNullableString(assignee['name'] ?? json['assignee_name']),
      assigneeAvatar: asNullableString(
        assignee['avatar'] ?? assignee['avatar_url'] ?? assignee['photo'],
      ),
      assigneeDesignation: asNullableString(
        assignee['designation'] ??
            json['assignee_designation'] ??
            json['designation'],
      ),
      creatorId: rawCreatorId > 0 ? rawCreatorId : null,
      creatorName: asNullableString(creator['name'] ?? json['creator_name']),
      creatorRole: asNullableString(
        creator['role'] ?? creator['user_role'] ?? json['creator_role'],
      ),
      canDelete: json.containsKey('can_delete') ? asBool(json['can_delete']) : null,
      department: asNullableString(json['department'] ?? assignee['department']),
      reviewStatus: asNullableString(json['review_status']),
      completedAt: asNullableString(json['completed_at']),
      updatedAt: asNullableString(json['updated_at']),
      comments: asMapList(json['comments']).map(TaskCommentModel.fromJson).toList(),
      subtasks: asMapList(json['subtasks']).map(TaskSubtaskModel.fromJson).toList(),
    );
  }
}

class LeadNoteModel {
  const LeadNoteModel({
    required this.id,
    required this.note,
    this.authorName,
    this.createdAt,
  });

  final int id;
  final String note;
  final String? authorName;
  final String? createdAt;

  factory LeadNoteModel.fromJson(Map<String, dynamic> json) {
    final user = asMap(json['user'] ?? json['author']);
    return LeadNoteModel(
      id: asInt(json['id']),
      note: asString(json['note'] ?? json['body'] ?? json['content']),
      authorName: asNullableString(user['name'] ?? json['author_name']),
      createdAt: asNullableString(json['created_at']),
    );
  }
}

class FollowupModel {
  const FollowupModel({
    required this.id,
    required this.title,
    required this.scheduledAt,
    this.status = 'pending',
    this.notes,
    this.leadName,
    this.leadId,
  });

  final int id;
  final String title;
  final String scheduledAt;
  final String status;
  final String? notes;
  final String? leadName;
  final int? leadId;

  bool get isCompleted => status.toLowerCase() == 'completed';

  factory FollowupModel.fromJson(Map<String, dynamic> json) {
    final lead = asMap(json['lead']);
    return FollowupModel(
      id: asInt(json['id']),
      title: asString(
        json['title'] ?? json['subject'] ?? json['type'],
        fallback: 'Follow-up',
      ),
      scheduledAt: asString(
        json['scheduled_at'] ?? json['follow_up_at'] ?? json['due_at'] ?? json['date'],
      ),
      status: asString(
        json['status'] ?? (asBool(json['is_completed']) ? 'completed' : 'pending'),
      ),
      notes: asNullableString(json['notes'] ?? json['description']),
      leadName: asNullableString(lead['name'] ?? json['lead_name']),
      leadId: asNullableInt(json['lead_id'] ?? lead['id']),
    );
  }
}

class LeadModel {
  const LeadModel({
    required this.id,
    required this.name,
    required this.status,
    this.email,
    this.phone,
    this.company,
    this.source,
    this.estimatedValue,
    this.notes = const [],
    this.followups = const [],
  });

  final int id;
  final String name;
  final String status;
  final String? email;
  final String? phone;
  final String? company;
  final String? source;
  final double? estimatedValue;
  final List<LeadNoteModel> notes;
  final List<FollowupModel> followups;

  factory LeadModel.fromJson(Map<String, dynamic> json) {
    return LeadModel(
      id: asInt(json['id']),
      name: asString(json['name'] ?? json['contact_name'], fallback: 'Lead'),
      status: asString(json['status'], fallback: 'new'),
      email: asNullableString(json['email']),
      phone: asNullableString(json['phone'] ?? json['mobile']),
      company: asNullableString(json['company'] ?? json['company_name']),
      source: asNullableString(json['source']),
      estimatedValue: json['estimated_value'] != null || json['value'] != null
          ? asDouble(json['estimated_value'] ?? json['value'])
          : null,
      notes: asMapList(json['notes']).map(LeadNoteModel.fromJson).toList(),
      followups: asMapList(json['followups']).map(FollowupModel.fromJson).toList(),
    );
  }
}

class TeamMemberModel {
  const TeamMemberModel({
    required this.id,
    required this.name,
    required this.email,
    this.phone,
    this.avatar,
    this.designation,
    this.department,
    this.status,
    this.raw = const {},
  });

  final int id;
  final String name;
  final String email;
  final String? phone;
  final String? avatar;
  final String? designation;
  final String? department;
  final String? status;
  final Map<String, dynamic> raw;

  factory TeamMemberModel.fromJson(Map<String, dynamic> json) {
    return TeamMemberModel(
      id: asInt(json['id']),
      name: asString(json['name'], fallback: 'Staff'),
      email: asString(json['email']),
      phone: asNullableString(
        json['phone'] ?? json['mobile'] ?? json['phone_number'],
      ),
      avatar: asNullableString(
        json['avatar'] ?? json['avatar_url'] ?? json['photo'],
      ),
      designation: asNullableString(json['designation'] ?? json['role']),
      department: asNullableString(json['department']),
      status: asNullableString(json['status']),
      raw: json,
    );
  }
}

class TeamChatMessageModel {
  const TeamChatMessageModel({
    required this.id,
    required this.body,
    required this.isMine,
    this.senderName,
    this.createdAt,
  });

  final int id;
  final String body;
  final bool isMine;
  final String? senderName;
  final String? createdAt;

  factory TeamChatMessageModel.fromJson(
    Map<String, dynamic> json, {
    int? currentUserId,
  }) {
    final sender = asMap(json['sender'] ?? json['user']);
    final senderId = asNullableInt(json['sender_id'] ?? sender['id']);
    return TeamChatMessageModel(
      id: asInt(json['id']),
      body: asString(json['body'] ?? json['message'] ?? json['content']),
      isMine: json.containsKey('is_mine')
          ? asBool(json['is_mine'])
          : (currentUserId != null && senderId == currentUserId),
      senderName: asNullableString(sender['name'] ?? json['sender_name']),
      createdAt: asNullableString(json['created_at']),
    );
  }
}

class TeamChatThreadModel {
  const TeamChatThreadModel({
    required this.userId,
    required this.name,
    this.lastMessage,
    this.unreadCount = 0,
    this.updatedAt,
  });

  final int userId;
  final String name;
  final String? lastMessage;
  final int unreadCount;
  final String? updatedAt;

  factory TeamChatThreadModel.fromJson(Map<String, dynamic> json) {
    final peer = asMap(json['user'] ?? json['peer'] ?? json['participant']);
    return TeamChatThreadModel(
      userId: asInt(json['user_id'] ?? peer['id'] ?? json['id']),
      name: asString(
        peer['name'] ?? json['name'] ?? json['user_name'],
        fallback: 'Team Member',
      ),
      lastMessage: asNullableString(
        json['last_message'] ?? json['last_message_preview'],
      ),
      unreadCount: asInt(json['unread_count']),
      updatedAt: asNullableString(json['last_message_at'] ?? json['updated_at']),
    );
  }
}

class TicketReplyModel {
  const TicketReplyModel({
    required this.id,
    required this.message,
    this.authorName,
    this.createdAt,
  });

  final int id;
  final String message;
  final String? authorName;
  final String? createdAt;

  factory TicketReplyModel.fromJson(Map<String, dynamic> json) {
    final user = asMap(json['user'] ?? json['author']);
    return TicketReplyModel(
      id: asInt(json['id']),
      message: asString(json['message'] ?? json['body'] ?? json['reply']),
      authorName: asNullableString(user['name'] ?? json['author_name']),
      createdAt: asNullableString(json['created_at']),
    );
  }
}

class TicketModel {
  const TicketModel({
    required this.id,
    required this.subject,
    required this.status,
    this.priority = 'medium',
    this.description,
    this.attachmentUrl,
    this.createdAt,
    this.replies = const [],
  });

  final int id;
  final String subject;
  final String status;
  final String priority;
  final String? description;
  final String? attachmentUrl;
  final String? createdAt;
  final List<TicketReplyModel> replies;

  factory TicketModel.fromJson(Map<String, dynamic> json) {
    return TicketModel(
      id: asInt(json['id']),
      subject: asString(json['subject'] ?? json['title'], fallback: 'Ticket'),
      status: asString(json['status'], fallback: 'open'),
      priority: asString(json['priority'], fallback: 'medium'),
      description: asNullableString(json['description'] ?? json['message']),
      attachmentUrl: asNullableString(
        json['attachment_url'] ?? json['attachment'],
      ),
      createdAt: asNullableString(json['created_at']),
      replies: asMapList(json['replies'] ?? json['comments'])
          .map(TicketReplyModel.fromJson)
          .toList(),
    );
  }
}

class WhatsappMessageModel {
  const WhatsappMessageModel({
    required this.id,
    required this.body,
    required this.isOutgoing,
    this.mediaUrl,
    this.mediaType,
    this.createdAt,
  });

  final int id;
  final String body;
  final bool isOutgoing;
  final String? mediaUrl;
  final String? mediaType;
  final String? createdAt;

  factory WhatsappMessageModel.fromJson(Map<String, dynamic> json) {
    final direction = asString(json['direction']).toLowerCase();
    return WhatsappMessageModel(
      id: asInt(json['id']),
      body: asString(json['body'] ?? json['message'] ?? json['caption']),
      isOutgoing: json.containsKey('is_outgoing')
          ? asBool(json['is_outgoing'])
          : (direction == 'outbound' || direction == 'outgoing'),
      mediaUrl: asNullableString(json['media_url']),
      mediaType: asNullableString(json['media_type'] ?? json['type']),
      createdAt: asNullableString(json['created_at'] ?? json['sent_at']),
    );
  }
}

class WhatsappConversationModel {
  const WhatsappConversationModel({
    required this.id,
    required this.contactName,
    this.contactPhone,
    this.lastMessage,
    this.unreadCount = 0,
    this.updatedAt,
    this.messages = const [],
  });

  final int id;
  final String contactName;
  final String? contactPhone;
  final String? lastMessage;
  final int unreadCount;
  final String? updatedAt;
  final List<WhatsappMessageModel> messages;

  factory WhatsappConversationModel.fromJson(Map<String, dynamic> json) {
    return WhatsappConversationModel(
      id: asInt(json['id']),
      contactName: asString(
        json['contact_name'] ?? json['name'] ?? json['phone'],
        fallback: 'Contact',
      ),
      contactPhone: asNullableString(json['phone'] ?? json['contact_phone']),
      lastMessage: asNullableString(
        json['last_message'] ?? json['last_message_preview'],
      ),
      unreadCount: asInt(json['unread_count']),
      updatedAt: asNullableString(json['last_message_at'] ?? json['updated_at']),
      messages: asMapList(json['messages'])
          .map(WhatsappMessageModel.fromJson)
          .toList(),
    );
  }
}

