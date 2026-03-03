import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../features/auth/presentation/pages/login_page.dart';
import '../../features/auth/presentation/pages/register_page.dart';
import '../../features/auth/presentation/pages/pending_approval_page.dart';
import '../../features/auth/presentation/pages/otp_login_page.dart';
import '../../features/employee/presentation/pages/floor_list_page.dart';
import '../../features/employee/presentation/pages/slot_grid_page.dart';
import '../../features/admin/presentation/pages/admin_home_page.dart';
import '../../features/service_helper/presentation/pages/sh_floor_list_page.dart';
import '../../features/service_helper/presentation/pages/sh_slot_page.dart';
import '../../features/super_admin/presentation/pages/super_admin_home_page.dart';
import '../storage/token_storage.dart';

final appRouter = GoRouter(
  initialLocation: '/login',
  redirect: (context, state) async {
    final token = await TokenStorage.getToken();
    final role = await TokenStorage.getRole();

    final isLoginPath = state.matchedLocation == '/login' ||
        state.matchedLocation == '/register' ||
        state.matchedLocation == '/otp-login' ||
        state.matchedLocation == '/super-admin/login';

    if (token == null) {
      return isLoginPath ? null : '/login';
    }

    // If logged in and on a login page, redirect to correct home
    if (isLoginPath) {
      switch (role) {
        case 'employee': return '/employee/floors';
        case 'admin': return '/admin';
        case 'service_helper': return '/sh/floors';
        case 'super_admin': return '/super-admin';
        default: return '/login';
      }
    }
    return null;
  },
  routes: [
    // Auth
    GoRoute(path: '/login', builder: (_, __) => const LoginPage()),
    GoRoute(path: '/register', builder: (_, __) => const RegisterPage()),
    GoRoute(path: '/pending-approval', builder: (_, __) => const PendingApprovalPage()),
    GoRoute(path: '/otp-login', builder: (_, __) => const OtpLoginPage()),

    // Employee
    GoRoute(path: '/employee/floors', builder: (_, __) => const FloorListPage()),
    GoRoute(
      path: '/employee/floors/:floorId/slots',
      builder: (_, state) => SlotGridPage(
        floorId: int.parse(state.pathParameters['floorId']!),
        floorNumber: state.uri.queryParameters['floor'] ?? '',
      ),
    ),

    // Admin
    GoRoute(path: '/admin', builder: (_, __) => const AdminHomePage()),

    // Service Helper
    GoRoute(path: '/sh/floors', builder: (_, __) => const ShFloorListPage()),
    GoRoute(
      path: '/sh/floors/:floorId/slots',
      builder: (_, state) => ShSlotPage(
        floorId: int.parse(state.pathParameters['floorId']!),
        floorNumber: state.uri.queryParameters['floor'] ?? '',
      ),
    ),

    // Super Admin
    GoRoute(path: '/super-admin', builder: (_, __) => const SuperAdminHomePage()),
  ],
  errorBuilder: (context, state) => Scaffold(
    body: Center(child: Text('Page not found: ${state.error}')),
  ),
);
