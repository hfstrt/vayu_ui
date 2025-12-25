
import 'package:get/get.dart';

import 'feature/mission_home/controller/drone_controller.dart';
import 'feature/mission_home/controller/mission_controller.dart';

class GeneralBindings extends Bindings {
  @override
  void dependencies() {
    // Controllers

    // Get.put(HomeController(), permanent: true);


    Get.lazyPut(() => MissionController(), fenix: true);
    Get.lazyPut(() => DroneController(), fenix: true);

    // Services
    // Get.lazyPut(() => ProfileService(), fenix: true);

  }
}
