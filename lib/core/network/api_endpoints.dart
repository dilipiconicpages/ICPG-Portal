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
  static const String staffTaskDelegates = '/staff/tasks/delegates';
  static String staffTask(int id) => '/staff/tasks/$id';
  static String staffTaskDelegate(int id) => '/staff/tasks/$id/delegate';
  static String staffTaskStatus(int id) => '/staff/tasks/$id/status';
  static String staffTaskComments(int id) => '/staff/tasks/$id/comments';
  static String staffTaskComment(int taskId, int commentId) =>
      '/staff/tasks/$taskId/comments/$commentId';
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
  static const String adminLeadsBulkReassign = '/admin/leads/bulk-reassign';
  static const String adminLeadsImport = '/admin/leads/import';
  static const String adminLeadsTrash = '/admin/leads/trash';
  static String adminLead(int id) => '/admin/leads/$id';
  static String adminLeadStatus(int id) => '/admin/leads/$id/status';
  static String adminLeadNotes(int id) => '/admin/leads/$id/notes';
  static String adminLeadNote(int leadId, int noteId) =>
      '/admin/leads/$leadId/notes/$noteId';
  static String adminLeadFollowups(int id) => '/admin/leads/$id/followups';
  static String adminLeadFollowupComplete(int leadId, int followupId) =>
      '/admin/leads/$leadId/followups/$followupId/complete';
  static String adminLeadConvert(int id) => '/admin/leads/$id/convert';
  static String adminLeadReassign(int id) => '/admin/leads/$id/reassign';
  static String adminLeadRestore(int id) => '/admin/leads/$id/restore';
  static String adminLeadForceDelete(int id) => '/admin/leads/$id/force';
  static const String adminFollowups = '/admin/followups';
  static const String adminLeadSegments = '/admin/lead-segments';
  static const String adminLeadSegmentFields = '/admin/lead-segments/fields';
  static const String adminLeadSegmentPreview = '/admin/lead-segments/preview';
  static String adminLeadSegment(int id) => '/admin/lead-segments/$id';

  // Admin WhatsApp
  static const String adminWaStatus = '/admin/wa/status';
  static const String adminWaReconnect = '/admin/wa/reconnect';
  static const String adminWaQr = '/admin/wa/qr';
  static const String adminWaLogout = '/admin/wa/logout';
  static const String adminWaConnectionLogs = '/admin/wa/connection-logs';
  static const String adminWaDashboard = '/admin/wa/dashboard';
  static const String adminWaConversations = '/admin/wa/conversations';
  static String adminWaConversation(int id) => '/admin/wa/conversations/$id';
  static String adminWaConversationLinkLead(int id) =>
      '/admin/wa/conversations/$id/link-lead';
  static String adminWaConversationMessages(int id) =>
      '/admin/wa/conversations/$id/messages';
  static String adminWaConversationMedia(int id) =>
      '/admin/wa/conversations/$id/messages/media';
  static String adminWaMessageRetry(int id) => '/admin/wa/messages/$id/retry';
  static String adminWaMessageMedia(int id) => '/admin/wa/messages/$id/media';
  static String adminWaConversationNotes(int id) =>
      '/admin/wa/conversations/$id/notes';
  static String adminWaConversationNote(int id, int noteId) =>
      '/admin/wa/conversations/$id/notes/$noteId';
  static String adminWaConversationTags(int id) =>
      '/admin/wa/conversations/$id/tags';
  static String adminWaConversationTag(int id, int tagId) =>
      '/admin/wa/conversations/$id/tags/$tagId';
  static String adminWaConversationFollowups(int id) =>
      '/admin/wa/conversations/$id/followups';
  static const String adminWaFollowups = '/admin/wa/followups';
  static const String adminWaTags = '/admin/wa/tags';
  static String adminWaTag(int id) => '/admin/wa/tags/$id';
  static const String adminWaContacts = '/admin/wa/contacts';
  static String adminWaContact(int id) => '/admin/wa/contacts/$id';
  static String adminWaContactLinkLead(int id) =>
      '/admin/wa/contacts/$id/link-lead';
  static String adminLeadWhatsappMessages(int id) =>
      '/admin/leads/$id/whatsapp/messages';
  static String adminLeadWhatsapp(int id) => '/admin/leads/$id/whatsapp';
  static String adminLeadWhatsappMedia(int id) =>
      '/admin/leads/$id/whatsapp/media';
  static const String adminWaTemplates = '/admin/wa/templates';
  static const String adminWaQuickReplies = '/admin/wa/quick-replies';
  static String adminWaTemplate(int id) => '/admin/wa/templates/$id';
  static String adminWaTemplatePreview(int id) =>
      '/admin/wa/templates/$id/preview';
  static const String adminWaCampaigns = '/admin/wa/campaigns';
  static const String adminWaCampaignsPreview = '/admin/wa/campaigns/preview';
  static String adminWaCampaign(int id) => '/admin/wa/campaigns/$id';
  static String adminWaCampaignAction(int id, String action) =>
      '/admin/wa/campaigns/$id/$action';

  // Admin Email Marketing
  static const String adminMarketingDashboard = '/admin/marketing/dashboard';
  static const String adminMarketingReports = '/admin/marketing/reports';
  static const String adminMarketingTemplates = '/admin/marketing/templates';
  static const String adminMarketingTemplatesFormData =
      '/admin/marketing/templates/form-data';
  static String adminMarketingTemplate(int id) =>
      '/admin/marketing/templates/$id';
  static const String adminMarketingTemplatesAssist =
      '/admin/marketing/templates/assist';
  static const String adminMarketingCampaigns = '/admin/marketing/campaigns';
  static const String adminMarketingCampaignsQuick =
      '/admin/marketing/campaigns/quick';
  static const String adminMarketingCampaignsFormData =
      '/admin/marketing/campaigns/form-data';
  static const String adminMarketingCampaignsPreview =
      '/admin/marketing/campaigns/preview';
  static String adminMarketingCampaign(int id) =>
      '/admin/marketing/campaigns/$id';
  static String adminMarketingCampaignProgress(int id) =>
      '/admin/marketing/campaigns/$id/progress';
  static String adminMarketingCampaignAction(int id, String action) =>
      '/admin/marketing/campaigns/$id/$action';
  static const String adminMarketingLeadEmailTemplates =
      '/admin/marketing/lead-email/templates';
  static const String adminMarketingLeadEmailPreview =
      '/admin/marketing/lead-email/preview';
  static const String adminMarketingLeadEmailTest =
      '/admin/marketing/lead-email/test';
  static const String adminMarketingLeadEmailSend =
      '/admin/marketing/lead-email/send';
  static const String adminMarketingSuppressions =
      '/admin/marketing/suppressions';
  static String adminMarketingSuppression(int id) =>
      '/admin/marketing/suppressions/$id';

  static const String adminCustomers = '/admin/customers';
  static String adminCustomer(int id) => '/admin/customers/$id';

  static const String adminProjects = '/admin/projects';
  static String adminProject(int id) => '/admin/projects/$id';
  static String adminProjectTasks(int id) => '/admin/projects/$id/tasks';
  static String adminProjectUpdates(int id) => '/admin/projects/$id/updates';
  static String adminProjectUpdate(int projectId, int updateId) =>
      '/admin/projects/$projectId/updates/$updateId';

  static const String adminTeam = '/admin/team';
  static String adminTeamMemberTasks(int userId) => '/admin/team/$userId/tasks';
  static const String adminTaskPool = '/admin/task-pool';
  static const String adminTasks = '/admin/tasks';
  static const String adminTasksStats = '/admin/tasks/stats';
  static String adminTask(int id) => '/admin/tasks/$id';
  static String adminTaskStatus(int id) => '/admin/tasks/$id/status';
  static String adminTaskDelegate(int id) => '/admin/tasks/$id/delegate';
  static String adminTaskEscalate(int id) => '/admin/tasks/$id/escalate';
  static String adminTaskRework(int id) => '/admin/tasks/$id/rework';
  static String adminTaskReviewSubmit(int id) =>
      '/admin/tasks/$id/review/submit';
  static String adminTaskReviewDecide(int id) =>
      '/admin/tasks/$id/review/decide';
  static String adminTaskComments(int id) => '/admin/tasks/$id/comments';
  static String adminTaskComment(int taskId, int commentId) =>
      '/admin/tasks/$taskId/comments/$commentId';
  static String adminTaskSubtasks(int id) => '/admin/tasks/$id/subtasks';
  static String adminTaskSubtask(int taskId, int subtaskId) =>
      '/admin/tasks/$taskId/subtasks/$subtaskId';
  static String adminTaskCollaborators(int id) =>
      '/admin/tasks/$id/collaborators';
  static String adminTaskCollaborator(int taskId, int userId) =>
      '/admin/tasks/$taskId/collaborators/$userId';
  static String adminTaskAttachments(int id) => '/admin/tasks/$id/attachments';
  static String adminTaskAttachment(int taskId, int attachmentId) =>
      '/admin/tasks/$taskId/attachments/$attachmentId';

  static const String adminInvoices = '/admin/invoices';
  static String adminInvoice(int id) => '/admin/invoices/$id';
  static String adminInvoiceSend(int id) => '/admin/invoices/$id/send';
  static String adminInvoiceCancel(int id) => '/admin/invoices/$id/cancel';
  static String adminInvoicePayments(int id) => '/admin/invoices/$id/payments';
  static String adminInvoicePayment(int paymentId) =>
      '/admin/invoice-payments/$paymentId';
  static String adminInvoicePdf(int id) => '/admin/invoices/$id/pdf';
  static String adminInvoiceWhatsapp(int id) => '/admin/invoices/$id/whatsapp';
  static const String adminRecurringInvoices = '/admin/recurring-invoices';
  static const String adminRecurringInvoicesFormData =
      '/admin/recurring-invoices/form-data';
  static String adminRecurringInvoice(int id) =>
      '/admin/recurring-invoices/$id';
  static String adminRecurringInvoiceToggle(int id) =>
      '/admin/recurring-invoices/$id/toggle';
  static String adminRecurringInvoiceGenerate(int id) =>
      '/admin/recurring-invoices/$id/generate';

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

