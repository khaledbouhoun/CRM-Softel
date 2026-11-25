import 'package:get/get.dart';

import '../controllers/news_controllers.dart';

class NewsBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut(() => NewsController(repository: Get.find()));
  }
}
