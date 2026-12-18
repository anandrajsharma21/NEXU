import '../../features/purchases/presentation/purchase_screen.dart';
import '../../features/invoices/presentation/invoice_screen.dart';
import '../../features/finance/presentation/monthly_activity_screen.dart';
import '../../features/finance/presentation/journal_screen.dart';
import '../../features/employees/presentation/employees_screen.dart';
import '../../features/workspace/presentation/screens/workspace_members_screen.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/workspace/domain/models/workspace_status.dart';

import '../../features/workspace/presentation/screens/workspace_gate_screen.dart';
import '../../features/workspace/presentation/screens/workspace_welcome_screen.dart';
import '../../features/workspace/presentation/screens/create_workspace_screen.dart';
import '../../features/workspace/presentation/screens/workspace_selection_screen.dart';

import '../../features/workspace/presentation/providers/workspace_initialization_provider.dart';

import '../../features/workspace/presentation/screens/business_profile_screen.dart';

// CORE
import '../../core/constants/feature_availability.dart';
import '../../core/services/onboarding_service.dart';

// SPLASH AND ONBOARDING
import '../../features/splash/presentation/splash_screen.dart';
import '../../features/onboarding/presentation/onboarding_screen.dart';

// AUTHENTICATION
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/register_screen.dart';
import '../../features/auth/presentation/forgot_password_screen.dart';
import '../../features/auth/presentation/session_screen.dart';
import '../../features/auth/presentation/verify_email_screen.dart';

import '../../features/auth/presentation/providers/auth_session_provider.dart';

import '../../features/customers/presentation/customers_screen.dart';

import '../../features/suppliers/presentation/suppliers_screen.dart';

// BUSINESS MODULES
import '../../features/dashboard/presentation/dashboard_screen.dart';
import '../../features/finance/presentation/finance_screen.dart';
import '../../features/inventory/presentation/inventory_screen.dart';
import '../../features/notifications/presentation/stock_notifications_screen.dart';
import '../../features/sales/presentation/sales_screen.dart';

// SETTINGS
import '../../features/settings/presentation/more_screen.dart';
import '../../features/settings/presentation/appearance_screen.dart';

// NAVIGATION
import '../navigation/app_shell.dart';
import 'app_routes.dart';
import 'router_refresh_notifier.dart';

// ==================================================
// APP ROUTER PROVIDER
// ==================================================

final appRouterProvider = Provider<GoRouter>((ref) {
  final rootNavigatorKey = GlobalKey<NavigatorState>();

  final refreshNotifier = RouterRefreshNotifier();

  // Refresh navigation when authentication changes.
  ref.listen(authSessionProvider, (previous, next) {
    refreshNotifier.refresh();
  });

  ref.listen(workspaceInitializationProvider, (previous, next) {
    refreshNotifier.refresh();
  });

  final router = GoRouter(
    navigatorKey: rootNavigatorKey,

    initialLocation: AppRoutes.splash,

    refreshListenable: refreshNotifier,

    // ==================================================
    // AUTHENTICATION GUARD
    // ==================================================
    redirect: (context, state) {
      final session = ref.read(authSessionProvider);
      final location = state.matchedLocation;

      final isStartupRoute =
          location == AppRoutes.splash || location == AppRoutes.onboarding;

      final isAuthRoute =
          location == AppRoutes.login ||
          location == AppRoutes.register ||
          location == AppRoutes.forgotPassword;

      final isSessionRoute = location == AppRoutes.session;

      final isVerificationRoute = location == AppRoutes.verifyEmail;

      final isWorkspaceGate = location == AppRoutes.workspace;

      final isWorkspaceWelcome = location == AppRoutes.workspaceWelcome;

      final isWorkspaceCreate = location == AppRoutes.workspaceCreate;

      final isWorkspaceSelection = location == AppRoutes.workspaceSelection;

      // Allow splash and onboarding.
      if (isStartupRoute) {
        return null;
      }

      // Restore authentication session.
      if (session.isLoading || session.hasError) {
        return isSessionRoute ? null : AppRoutes.session;
      }

      final user = session.asData?.value;

      // Authentication required.
      if (user == null) {
        return isAuthRoute ? null : AppRoutes.login;
      }

      // Email verification required.
      if (!user.emailVerified) {
        return isVerificationRoute ? null : AppRoutes.verifyEmail;
      }

      final workspace = ref.read(workspaceInitializationProvider);

      switch (workspace.status) {
        case WorkspaceStatus.unauthenticated:
          return AppRoutes.login;

        case WorkspaceStatus.verificationRequired:
          return AppRoutes.verifyEmail;

        case WorkspaceStatus.loading:
        case WorkspaceStatus.error:
          return isWorkspaceGate ? null : AppRoutes.workspace;

        case WorkspaceStatus.noWorkspace:
          if (isWorkspaceWelcome || isWorkspaceCreate) {
            return null;
          }

          return AppRoutes.workspaceWelcome;

        case WorkspaceStatus.selectionRequired:
          if (isWorkspaceSelection || isWorkspaceCreate) {
            return null;
          }

          return AppRoutes.workspaceSelection;

        case WorkspaceStatus.ready:
          if (!workspace.isReady) {
            return isWorkspaceGate ? null : AppRoutes.workspace;
          }

          // Allow creating or switching businesses.
          if (isWorkspaceCreate || isWorkspaceSelection) {
            return null;
          }

          if (isAuthRoute ||
              isSessionRoute ||
              isVerificationRoute ||
              isWorkspaceGate ||
              isWorkspaceWelcome) {
            return AppRoutes.home;
          }

          return null;
      }
    },

    // ==================================================
    // APPLICATION ROUTES
    // ==================================================
    routes: [
      // SPLASH

      GoRoute(
        path: AppRoutes.splash,

        builder: (context, state) {
          return SplashScreen(
            onFinished: () {
              if (!context.mounted) return;

              context.go(AppRoutes.onboarding);
            },
          );
        },
      ),

      // ONBOARDING
      GoRoute(
        path: AppRoutes.onboarding,

        builder: (context, state) {
          return const _OnboardingGate();
        },
      ),

      // SESSION RESTORATION
      GoRoute(
        path: AppRoutes.session,

        builder: (context, state) {
          return const SessionScreen();
        },
      ),

      // EMAIL VERIFICATION
      GoRoute(
        path: AppRoutes.verifyEmail,
        builder: (context, state) {
          return const VerifyEmailScreen();
        },
      ),

      // LOGIN
      GoRoute(
        path: AppRoutes.login,

        builder: (context, state) {
          return const LoginScreen();
        },
      ),

      // REGISTRATION
      GoRoute(
        path: AppRoutes.register,

        builder: (context, state) {
          return const RegisterScreen();
        },
      ),

      // FORGOT PASSWORD
      GoRoute(
        path: AppRoutes.forgotPassword,

        builder: (context, state) {
          return const ForgotPasswordScreen();
        },
      ),

      GoRoute(
        path: AppRoutes.businessProfile,

        builder: (context, state) {
          return const BusinessProfileScreen();
        },
      ),

      // WORKSPACE INITIALIZATION
      GoRoute(
        path: AppRoutes.workspaceMembers,
        builder: (context, state) => const WorkspaceMembersScreen(),
      ),
      GoRoute(
        path: AppRoutes.workspace,
        builder: (context, state) {
          return const WorkspaceGateScreen();
        },
      ),

      // WORKSPACE WELCOME
      GoRoute(
        path: AppRoutes.workspaceWelcome,
        builder: (context, state) {
          return WorkspaceWelcomeScreen(
            onCreateWorkspace: () {
              context.push(AppRoutes.workspaceCreate);
            },
          );
        },
      ),

      // CREATE WORKSPACE
      GoRoute(
        path: AppRoutes.workspaceCreate,
        builder: (context, state) {
          return CreateWorkspaceScreen(
            onWorkspaceCreated: (organizationId) {
              if (!context.mounted) return;

              context.go(AppRoutes.workspace);
            },
          );
        },
      ),

      // WORKSPACE SELECTION
      GoRoute(
        path: AppRoutes.workspaceSelection,
        builder: (context, state) {
          return WorkspaceSelectionScreen(
            onCreateWorkspace: () {
              context.push(AppRoutes.workspaceCreate);
            },
            onWorkspaceSelected: (organizationId) {
              if (!context.mounted) return;

              context.go(AppRoutes.workspace);
            },
          );
        },
      ),

      // ==================================================
      // PROTECTED MAIN NAVIGATION
      // ==================================================
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return AppShell(navigationShell: navigationShell);
        },

        branches: [
          // HOME

          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.home,

                builder: (context, state) {
                  return const DashboardScreen();
                },
              ),
            ],
          ),

          // FINANCE
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.finance,

                builder: (context, state) {
                  return const FinanceScreen();
                },
              ),
            ],
          ),

          if (FeatureAvailability.showDevelopmentModules) ...[
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: AppRoutes.sales,
                  builder: (context, state) => const SalesScreen(),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: AppRoutes.stock,
                  builder: (context, state) => const InventoryScreen(),
                ),
              ],
            ),
          ],

          // MORE
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.more,

                builder: (context, state) {
                  return const MoreScreen();
                },
              ),
            ],
          ),
        ],
      ),

      if (!FeatureAvailability.showDevelopmentModules) ...[
        GoRoute(
          path: AppRoutes.sales,
          redirect: (context, state) => AppRoutes.home,
        ),
        GoRoute(
          path: AppRoutes.stock,
          redirect: (context, state) => AppRoutes.home,
        ),
      ],

      if (FeatureAvailability.showDevelopmentModules)
        GoRoute(
          path: AppRoutes.notifications,
          builder: (context, state) => const StockNotificationsScreen(),
        ),

      if (FeatureAvailability.showDevelopmentModules)
        GoRoute(
          path: AppRoutes.customers,
          builder: (context, state) => const CustomersScreen(),
        ),

      if (FeatureAvailability.showDevelopmentModules)
        GoRoute(
          path: '/purchases',
          builder: (context, state) => const PurchaseScreen(),
        ),
      if (FeatureAvailability.showDevelopmentModules)
        GoRoute(
          path: AppRoutes.invoices,
          builder: (context, state) => const InvoiceScreen(),
        ),
      if (FeatureAvailability.showDevelopmentModules)
        GoRoute(
          path: AppRoutes.reports,
          builder: (context, state) => const MonthlyActivityScreen(),
        ),
      if (FeatureAvailability.showDevelopmentModules)
        GoRoute(
          path: AppRoutes.accounting,
          builder: (context, state) => const JournalScreen(),
        ),
      if (FeatureAvailability.showDevelopmentModules)
        GoRoute(
          path: AppRoutes.employees,
          builder: (context, state) => const EmployeesScreen(),
        ),
      GoRoute(
        path: AppRoutes.suppliers,
        builder: (context, state) => const SuppliersScreen(),
      ),

      // APPEARANCE
      GoRoute(
        path: AppRoutes.appearance,

        parentNavigatorKey: rootNavigatorKey,

        builder: (context, state) {
          return const AppearanceScreen();
        },
      ),
    ],

    // ==================================================
    // ERROR SCREEN
    // ==================================================
    errorBuilder: (context, state) {
      return Scaffold(
        appBar: AppBar(title: const Text('Page not found')),

        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),

            child: Column(
              mainAxisSize: MainAxisSize.min,

              children: [
                const Icon(Icons.error_outline_rounded, size: 56),

                const SizedBox(height: 16),

                const Text(
                  'This page is unavailable.',
                  textAlign: TextAlign.center,
                ),

                const SizedBox(height: 16),

                FilledButton(
                  onPressed: () {
                    context.go(AppRoutes.home);
                  },

                  child: const Text('Return to NEXU'),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );

  ref.onDispose(() {
    router.dispose();
    refreshNotifier.dispose();
  });

  return router;
});

// ==================================================
// ONBOARDING GATE
// ==================================================

class _OnboardingGate extends StatefulWidget {
  const _OnboardingGate();

  @override
  State<_OnboardingGate> createState() => _OnboardingGateState();
}

class _OnboardingGateState extends State<_OnboardingGate> {
  late Future<bool> _status;

  bool _forwardScheduled = false;

  @override
  void initState() {
    super.initState();

    _status = OnboardingService.isCompleted();
  }

  void _continueToSession() {
    if (!mounted) return;

    context.go(AppRoutes.session);
  }

  void _scheduleForward() {
    if (_forwardScheduled) return;

    _forwardScheduled = true;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _continueToSession();
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: _status,

      builder: (context, snapshot) {
        // LOADING

        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        // ERROR

        if (snapshot.hasError) {
          return Scaffold(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),

                child: Column(
                  mainAxisSize: MainAxisSize.min,

                  children: [
                    const Icon(Icons.error_outline_rounded, size: 48),

                    const SizedBox(height: 16),

                    const Text('Unable to load preferences.'),

                    const SizedBox(height: 12),

                    TextButton(
                      onPressed: () {
                        setState(() {
                          _forwardScheduled = false;

                          _status = OnboardingService.isCompleted();
                        });
                      },

                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        // RETURNING USER

        if (snapshot.data == true) {
          _scheduleForward();

          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        // FIRST-TIME USER

        return OnboardingScreen(onFinished: _continueToSession);
      },
    );
  }
}
