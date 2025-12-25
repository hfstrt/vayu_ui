
import '../feature/mission_home/screen/mission_home.dart';
import '../feature/welcome_screen/screen/welcome_screen.dart';
import '../utils/app_importer.dart';
import 'app_routes.dart';

class AppRoutePages {
  static var getPages = [
    GetPage(
      name: AppRoutes.start,
      page: () => WelcomeScreen(),
      transition: Transition.noTransition,
    ),

    GetPage(
      name: AppRoutes.home,
      page: () => MissionHome(),
      transition: Transition.downToUp,
      transitionDuration: Duration(milliseconds: 500)
    ),
  ];
}
