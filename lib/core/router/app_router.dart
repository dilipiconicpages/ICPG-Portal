import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/admin/presentation/admin_content_screen.dart';
import '../../features/admin/presentation/admin_crm_screen.dart';
import '../../features/admin/presentation/admin_finance_screen.dart';
import '../../features/admin/presentation/admin_operations_screen.dart';
import '../../features/admin/presentation/admin_shell.dart';
import '../../features/auth/presentation/auth_provider.dart';
import '../../features/auth/presentation/change_password_screen.dart';
import '../../features/auth/presentation/devices_screen.dart';
import '../../features/auth/presentation/forgot_password_screen.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/profile_screen.dart';
import '../../features/auth/presentation/splash_screen.dart';
import '../../features/client/presentation/client_onboarding_screen.dart';
import '../../features/client/presentation/client_portal_screens.dart';
import '../../features/notifications/presentation/notifications_screen.dart';
import '../../features/staff/presentation/admin_management_screens.dart';
import '../../features/staff/presentation/staff_attendance_screen.dart';
import '../../features/staff/presentation/staff_content_screen.dart';
import '../../features/staff/presentation/staff_expenses_screen.dart';
import '../../features/staff/presentation/staff_leaves_screen.dart';
import '../../features/staff/presentation/staff_marketing_screen.dart';
import '../../features/staff/presentation/staff_projects_screen.dart';
import '../../features/staff/presentation/staff_sales_screen.dart';
import '../../features/staff/presentation/staff_shell.dart';
import '../../features/staff/presentation/staff_tasks_screen.dart';
import '../../features/staff/presentation/staff_team_chat_screen.dart';
import '../../features/staff/presentation/staff_team_screen.dart';
import '../../features/staff/presentation/staff_tickets_screen.dart';
import '../../features/staff/presentation/staff_whatsapp_screen.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  final refreshListenable = ref.watch(authChangeNotifierProvider);

  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: refreshListenable,
    redirect: (context, state) {
      final auth = ref.read(authProvider);
      final location = state.matchedLocation;

      if (auth.status == AuthStatus.initializing) {
        return location == '/splash' ? null : '/splash';
      }

      if (!auth.isAuthenticated) {
        if (location == '/login' || location == '/forgot-password') {
          return null;
        }
        return '/login';
      }

      if (auth.needsClientOnboarding) {
        return location == '/client/onboarding' ? null : '/client/onboarding';
      }

      final home = switch (auth.role) {
        'admin' => '/admin',
        'client' => '/client',
        _ => '/staff',
      };

      if (location == '/splash' ||
          location == '/login' ||
          location == '/forgot-password' ||
          location == '/client/onboarding') {
        return home;
      }

      return null;
    },
    routes: [
      GoRoute(
        path: '/splash',
        builder: (_, _) => const SplashScreen(),
      ),
      GoRoute(
        path: '/login',
        builder: (_, _) => const LoginScreen(),
      ),
      GoRoute(
        path: '/forgot-password',
        builder: (_, _) => const ForgotPasswordScreen(),
      ),
      GoRoute(
        path: '/profile',
        builder: (_, _) => const ProfileScreen(),
      ),
      GoRoute(
        path: '/change-password',
        builder: (_, _) => const ChangePasswordScreen(),
      ),
      GoRoute(
        path: '/devices',
        builder: (_, _) => const DevicesScreen(),
      ),
      GoRoute(
        path: '/notifications',
        builder: (_, _) => const NotificationsScreen(),
      ),

      // Staff routes
      GoRoute(
        path: '/staff',
        builder: (_, _) => const StaffShellScreen(),
      ),
      GoRoute(
        path: '/staff/attendance',
        builder: (_, _) => const StaffAttendanceScreen(),
      ),
      GoRoute(
        path: '/staff/leaves',
        builder: (_, _) => const StaffLeavesScreen(),
      ),
      GoRoute(
        path: '/staff/leaves/approvals',
        builder: (_, _) => const StaffLeaveApprovalsScreen(),
      ),
      GoRoute(
        path: '/admin/attendance/daily',
        builder: (_, _) => const AdminDailySheetScreen(),
      ),
      GoRoute(
        path: '/admin/attendance/monthly',
        builder: (_, _) => const AdminMonthlySummaryScreen(),
      ),
      GoRoute(
        path: '/admin/leaves/balances',
        builder: (_, _) => const AdminLeaveBalancesScreen(),
      ),
      GoRoute(
        path: '/staff/expenses',
        builder: (_, _) => const StaffExpensesScreen(),
      ),
      GoRoute(
        path: '/staff/projects/:id',
        builder: (_, state) => StaffProjectDetailScreen(
          projectId: int.parse(state.pathParameters['id']!),
        ),
      ),
      GoRoute(
        path: '/staff/tasks/:id',
        builder: (_, state) => StaffTaskDetailScreen(
          taskId: int.parse(state.pathParameters['id']!),
        ),
      ),
      GoRoute(
        path: '/staff/sales',
        redirect: (_, _) =>
            ref.read(authProvider).user?.canAccessSales == true ? null : '/staff',
        builder: (_, _) => const StaffSalesScreen(),
      ),
      GoRoute(
        path: '/staff/leads/:id',
        builder: (_, state) => StaffLeadDetailScreen(
          leadId: int.parse(state.pathParameters['id']!),
        ),
      ),
      GoRoute(
        path: '/staff/team',
        builder: (_, _) => const StaffTeamScreen(),
      ),
      GoRoute(
        path: '/staff/team/:id',
        builder: (_, state) => StaffTeamMemberDetailScreen(
          userId: int.parse(state.pathParameters['id']!),
        ),
      ),
      GoRoute(
        path: '/staff/team-chat',
        builder: (_, _) => const StaffTeamChatListScreen(),
      ),
      GoRoute(
        path: '/staff/team-chat/:id',
        builder: (_, state) => StaffTeamChatThreadScreen(
          userId: int.parse(state.pathParameters['id']!),
          peerName: state.uri.queryParameters['name'],
        ),
      ),
      GoRoute(
        path: '/staff/tickets',
        builder: (_, _) => const StaffTicketsListScreen(),
      ),
      GoRoute(
        path: '/staff/tickets/:id',
        builder: (_, state) => StaffTicketDetailScreen(
          ticketId: int.parse(state.pathParameters['id']!),
        ),
      ),
      GoRoute(
        path: '/staff/content',
        redirect: (_, _) =>
            ref.read(authProvider).user?.canAccessMarketing == true ? null : '/staff',
        builder: (_, _) => const StaffContentListScreen(),
      ),
      GoRoute(
        path: '/staff/content/:id',
        redirect: (_, _) =>
            ref.read(authProvider).user?.canAccessMarketing == true ? null : '/staff',
        builder: (_, state) => StaffContentDetailScreen(
          postId: int.parse(state.pathParameters['id']!),
        ),
      ),
      GoRoute(
        path: '/staff/marketing',
        redirect: (_, _) =>
            ref.read(authProvider).user?.canAccessMarketing == true ? null : '/staff',
        builder: (_, _) => const StaffMarketingScreen(),
      ),
      GoRoute(
        path: '/staff/whatsapp',
        redirect: (_, _) =>
            ref.read(authProvider).user?.canAccessMarketing == true ? null : '/staff',
        builder: (_, _) => const StaffWhatsappListScreen(),
      ),
      GoRoute(
        path: '/staff/whatsapp/:id',
        redirect: (_, _) =>
            ref.read(authProvider).user?.canAccessMarketing == true ? null : '/staff',
        builder: (_, state) => StaffWhatsappChatScreen(
          conversationId: int.parse(state.pathParameters['id']!),
        ),
      ),

      // Admin routes
      GoRoute(
        path: '/admin',
        builder: (_, _) => const AdminShellScreen(),
      ),
      GoRoute(
        path: '/admin/leads/:id',
        builder: (_, state) => AdminLeadDetailScreen(
          leadId: int.parse(state.pathParameters['id']!),
        ),
      ),
      GoRoute(
        path: '/admin/projects/:id',
        builder: (_, state) => AdminProjectDetailScreen(
          projectId: int.parse(state.pathParameters['id']!),
        ),
      ),
      GoRoute(
        path: '/admin/tasks/:id',
        builder: (_, state) => AdminTaskDetailScreen(
          taskId: int.parse(state.pathParameters['id']!),
        ),
      ),
      GoRoute(
        path: '/admin/invoices/:id',
        builder: (_, state) => AdminInvoiceDetailScreen(
          invoiceId: int.parse(state.pathParameters['id']!),
        ),
      ),
      GoRoute(
        path: '/admin/content/:id',
        builder: (_, state) => AdminContentDetailScreen(
          postId: int.parse(state.pathParameters['id']!),
        ),
      ),

      // Client routes
      GoRoute(
        path: '/client/onboarding',
        builder: (_, _) => const ClientOnboardingScreen(),
      ),
      GoRoute(
        path: '/client',
        builder: (_, _) => const ClientShellScreen(),
      ),
      GoRoute(
        path: '/client/profile',
        builder: (_, _) => const ClientProfileScreen(),
      ),
      GoRoute(
        path: '/client/projects/:id',
        builder: (_, state) => ClientProjectDetailScreen(
          projectId: int.parse(state.pathParameters['id']!),
        ),
      ),
      GoRoute(
        path: '/client/invoices/:id',
        builder: (_, state) => ClientInvoiceDetailScreen(
          invoiceId: int.parse(state.pathParameters['id']!),
        ),
      ),
      GoRoute(
        path: '/client/content/:id',
        builder: (_, state) => ClientContentDetailScreen(
          postId: int.parse(state.pathParameters['id']!),
        ),
      ),
    ],
  );
});

