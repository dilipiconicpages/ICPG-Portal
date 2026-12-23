class ApiEndpoints {
  const ApiEndpoints._();

  // Meta & Auth
  static const String meta = '/meta';
  static const String login = '/auth/login';
  static const String logout = '/auth/logout';
  static const String forgotPassword = '/auth/forgot-password';
  static const String resetPassword = '/auth/reset-password';
  static const String googleAvailable = '/auth/google/available';
  static const String me = '/me';
  static const String changePassword = '/me/change-password';

  // Devices & Notifications
  static const String devicesRegister = '/devices/register';
  static const String devicesUnregister = '/devices/unregister';
  static const String devices = '/devices';
  static String device(String token) => '/devices/${Uri.encodeComponent(token)}';

  static const String notifications = '/notifications';
  static const String notificationsUnreadCount = '/notifications/unread-count';
  static const String notificationsReadAll = '/notifications/read-all';
  static String notificationRead(String id) => '/notifications/$id/read';
  static String notificationUnread(String id) => '/notifications/$id/unread';
  static String notification(String id) => '/notifications/$id';

  // Staff
  static const String staffDashboard = '/staff/dashboard';
  static const String staffDashboardBreakdown = '/staff/dashboard/breakdown';
  static const String staffAttendanceStatus = '/staff/attendance/status';
  static const String staffAttendancePunchIn = '/staff/attendance/punch-in';
  static const String staffAttendancePunchOut = '/staff/attendance/punch-out';
  static const String staffAttendanceHeartbeat = '/staff/attendance/heartbeat';
  static const String staffAttendanceHistory = '/staff/attendance/history';
  static const String adminAttendanceDaily = '/admin/attendance/daily';
  static const String adminAttendanceMonthly = '/admin/attendance/monthly';

  static const String staffLeaves = '/staff/leaves';
  static const String staffLeavesApprovals = '/staff/leaves/approvals';
  static const String adminLeaveBalances = '/admin/leaves/balances';
  static String staffLeaveApprove(int id) => '/staff/leaves/$id/approve';
  static String staffLeaveReject(int id) => '/staff/leaves/$id/reject';

  static const String staffExpenses = '/staff/expenses';
  static String staffExpense(int id) => '/staff/expenses/$id';

  static const String staffProjects = '/staff/projects';
  static String staffProject(int id) => '/staff/projects/$id';
  static String staffProjectUpdates(int id) => '/staff/projects/$id/updates';
  static String staffProjectUpdate(int projectId, int updateId) =>
      '/staff/projects/$projectId/updates/$updateId';

  static const String staffTasks = '/staff/tasks';
  static const String staffTasksStats = '/staff/tasks/stats';
  static String staffTask(int id) => '/staff/tasks/$id';
  static String staffTaskStatus(int id) => '/staff/tasks/$id/status';
  static String staffTaskComments(int id) => '/staff/tasks/$id/comments';
  static String staffTaskSubtasks(int id) => '/staff/tasks/$id/subtasks';
  static String staffTaskSubtask(int taskId, int subtaskId) =>
      '/staff/tasks/$taskId/subtasks/$subtaskId';

  static const String staffLeads = '/staff/leads';
  static String staffLead(int id) => '/staff/leads/$id';
  static String staffLeadStatus(int id) => '/staff/leads/$id/status';
  static String staffLeadNotes(int id) => '/staff/leads/$id/notes';
  static String staffLeadFollowups(int id) => '/staff/leads/$id/followups';
  static String staffLeadFollowupComplete(int leadId, int followupId) =>
      '/staff/leads/$leadId/followups/$followupId/complete';

  static const String staffFollowupsCalendar = '/staff/followups/calendar';
  static const String staffSalesTracking = '/staff/sales-tracking';
  static const String staffTeam = '/staff/team';
  static String staffTeamMember(int id) => '/staff/team/$id';

  static const String staffTeamChat = '/staff/team-chat';
  static String staffTeamChatThread(int userId) => '/staff/team-chat/$userId';
  static String staffTeamChatMessages(int userId) =>
      '/staff/team-chat/$userId/messages';

  static const String staffTickets = '/staff/tickets';
  static String staffTicket(int id) => '/staff/tickets/$id';
  static String staffTicketReply(int id) => '/staff/tickets/$id/reply';
  static String staffTicketResolve(int id) => '/staff/tickets/$id/resolve';

  static const String staffContent = '/staff/content';
  static String staffContentPost(int id) => '/staff/content/$id';
  static String staffContentSubmitReview(int id) =>
      '/staff/content/$id/submit-review';
  static String staffContentMedia(int id) => '/staff/content/$id/media';

  static const String staffMarketingDashboard = '/staff/marketing/dashboard';
  static const String staffMarketingCampaigns = '/staff/marketing/campaigns';
  static const String staffWaTemplates = '/staff/wa/templates';
  static const String staffWaCampaigns = '/staff/wa/campaigns';

  static const String staffWhatsappConversations =
      '/staff/whatsapp/conversations';
  static String staffWhatsappConversation(int id) =>
      '/staff/whatsapp/conversations/$id';
  static String staffWhatsappMessages(int id) =>
      '/staff/whatsapp/conversations/$id/messages';
  static String staffWhatsappMedia(int id) =>
      '/staff/whatsapp/conversations/$id/messages/media';

  // Admin
  static const String adminLookups = '/admin/lookups';
  static const String adminLookupsEnums = '/admin/lookups/enums';
  static const String adminLookupsCustomers = '/admin/lookups/customers';
  static const String adminLookupsStaff = '/admin/lookups/staff';
  static const String adminLookupsProjects = '/admin/lookups/projects';
  static const String adminLookupsBrands = '/admin/lookups/brands';
  static const String adminLookupsServices = '/admin/lookups/services';
  static const String adminLookupsExpenseCategories =
      '/admin/lookups/expense-categories';

  static const String adminDashboard = '/admin/dashboard';
  static const String adminDashboardBreakdown = '/admin/dashboard/breakdown';

  static const String adminLeads = '/admin/leads';
  static const String adminLeadsStats = '/admin/leads/stats';
  static String adminLead(int id) => '/admin/leads/$id';
  static String adminLeadStatus(int id) => '/admin/leads/$id/status';
  static String adminLeadNotes(int id) => '/admin/leads/$id/notes';
  static String adminLeadNote(int leadId, int noteId) =>
      '/admin/leads/$leadId/notes/$noteId';
  static String adminLeadFollowups(int id) => '/admin/leads/$id/followups';
  static String adminLeadFollowupComplete(int leadId, int followupId) =>
      '/admin/leads/$leadId/followups/$followupId/complete';
  static String adminLeadConvert(int id) => '/admin/leads/$id/convert';

  static const String adminCustomers = '/admin/customers';
  static String adminCustomer(int id) => '/admin/customers/$id';

  static const String adminProjects = '/admin/projects';
  static String adminProject(int id) => '/admin/projects/$id';
  static String adminProjectTasks(int id) => '/admin/projects/$id/tasks';
  static String adminProjectUpdates(int id) => '/admin/projects/$id/updates';
  static String adminProjectUpdate(int projectId, int updateId) =>
      '/admin/projects/$projectId/updates/$updateId';

  static const String adminTasks = '/admin/tasks';
  static const String adminTasksStats = '/admin/tasks/stats';
  static String adminTask(int id) => '/admin/tasks/$id';
  static String adminTaskStatus(int id) => '/admin/tasks/$id/status';
  static String adminTaskComments(int id) => '/admin/tasks/$id/comments';
  static String adminTaskSubtasks(int id) => '/admin/tasks/$id/subtasks';
  static String adminTaskSubtask(int taskId, int subtaskId) =>
      '/admin/tasks/$taskId/subtasks/$subtaskId';

  static const String adminInvoices = '/admin/invoices';
  static String adminInvoice(int id) => '/admin/invoices/$id';
  static String adminInvoiceSend(int id) => '/admin/invoices/$id/send';
  static String adminInvoiceCancel(int id) => '/admin/invoices/$id/cancel';
  static String adminInvoicePayments(int id) => '/admin/invoices/$id/payments';
  static String adminInvoicePdf(int id) => '/admin/invoices/$id/pdf';

  static const String adminExpenses = '/admin/expenses';
  static const String adminExpensesPending = '/admin/expenses/pending';
  static const String adminExpensesStats = '/admin/expenses/stats';
  static const String adminExpensesCategories = '/admin/expenses/categories';
  static String adminExpense(int id) => '/admin/expenses/$id';
  static String adminExpenseDecide(int id) => '/admin/expenses/$id/decide';

  static const String adminContent = '/admin/content';
  static const String adminContentStats = '/admin/content/stats';
  static const String adminContentCalendar = '/admin/content/calendar';
  static String adminContentPost(int id) => '/admin/content/$id';
  static String adminContentMedia(int id) => '/admin/content/$id/media';
  static String adminContentSubmitReview(int id) =>
      '/admin/content/$id/submit-review';
  static String adminContentReview(int id) => '/admin/content/$id/review';
  static String adminContentPublish(int id) => '/admin/content/$id/publish';
  static String adminContentFail(int id) => '/admin/content/$id/fail';
  static String adminContentReschedule(int id) =>
      '/admin/content/$id/reschedule';
  static String adminContentMediaItem(int mediaId) =>
      '/admin/content/media/$mediaId';
  static String adminContentMediaDownload(int mediaId) =>
      '/admin/content/media/$mediaId/download';

  // Client
  static const String clientOnboarding = '/client/onboarding';
  static const String clientOnboardingLogo = '/client/onboarding/logo';
  static const String clientProfile = '/client/profile';
  static const String clientOverview = '/client/overview';
  static const String clientProjects = '/client/projects';
  static String clientProject(int id) => '/client/projects/$id';
  static const String clientInvoices = '/client/invoices';
  static String clientInvoice(int id) => '/client/invoices/$id';
  static String clientInvoicePdf(int id) => '/client/invoices/$id/pdf';
  static const String clientContent = '/client/content';
  static String clientContentPost(int id) => '/client/content/$id';
  static String clientMedia(int mediaId) => '/client/media/$mediaId';
  static String clientMediaDownload(int mediaId) =>
      '/client/media/$mediaId/download';
}

