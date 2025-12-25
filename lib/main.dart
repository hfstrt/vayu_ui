import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:vayu_rakshak/utils/strings.dart';

import 'feature/welcome_screen/screen/welcome_screen.dart';
import 'general_bindings.dart';
import 'route/app_observers.dart';
import 'route/app_pages.dart';
import 'route/app_routes.dart';
import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  Get.put(ThemeController());
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return GetBuilder<ThemeController>(
      builder: (themeController) => GetMaterialApp(
        debugShowCheckedModeBanner: false,
        title: appName,
        initialBinding: GeneralBindings(),
        navigatorObservers: [AppRouteObservers()],
        getPages: AppRoutePages.getPages,
        initialRoute: AppRoutes.start,
        // home:  WelcomeScreen(),

        // Theme configuration
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: themeController.isDarkMode ? ThemeMode.dark : ThemeMode.light,

        // Performance optimizations
        defaultTransition: Transition.cupertino,
        transitionDuration: const Duration(milliseconds: 300),
        smartManagement: SmartManagement.keepFactory,
      ),
    );
  }
}