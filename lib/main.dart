import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'core/providers/appearance_provider.dart';
import 'core/services/firebase_environment.dart';
import 'core/theme/app_theme_engine.dart';
import 'core/widgets/app_widgets.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProviderScope(child: _Startup()));
}

class _Startup extends ConsumerStatefulWidget {
  const _Startup();

  @override
  ConsumerState<_Startup> createState() => _StartupState();
}

class _StartupState extends ConsumerState<_Startup> {
  late Future<void> _initialization;

  @override
  void initState() {
    super.initState();
    _initialization = _initialize();
  }

  Future<void> _initialize() async {
    try {
      await FirebaseEnvironment.initialize();
    } catch (error, stackTrace) {
      if (kDebugMode) {
        debugPrint('NEXU Firebase initialization failed: $error');
        debugPrintStack(stackTrace: stackTrace);
      }
      rethrow;
    }
    if (!mounted) return;
    try {
      await ref.read(appearanceProvider.notifier).loadPreferences();
    } catch (error) {
      debugPrint('Unable to restore appearance preferences: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: _initialization,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.done &&
            !snapshot.hasError) {
          return const NexuApp();
        }

        final failed = snapshot.connectionState == ConnectionState.done;
        final appearance = ref.watch(appearanceProvider);
        return MaterialApp(
          title: 'NEXU',
          debugShowCheckedModeBanner: false,
          theme: AppThemeEngine.light(appearance.designStyle),
          darkTheme: AppThemeEngine.dark(appearance.designStyle),
          themeMode: appearance.themeMode,
          // Leave the incoming route for NexuApp to handle after startup.
          builder: (context, child) => Scaffold(
            body: SafeArea(
              child: Center(
                child: failed
                    ? Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text('Unable to start NEXU'),
                            const SizedBox(height: 16),
                            AppButton(
                              label: 'Try again',
                              isFullWidth: false,
                              onPressed: () => setState(() {
                                _initialization = _initialize();
                              }),
                            ),
                          ],
                        ),
                      )
                    : const CircularProgressIndicator(
                        semanticsLabel: 'Starting NEXU',
                      ),
              ),
            ),
          ),
        );
      },
    );
  }
}
