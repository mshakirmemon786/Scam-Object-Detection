import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:scaim_project/screens/pages/1getstarted.dart';
// import 'package:green_zone_living/screens/mainscreens/btmbarpages/inbox/inbox.dart';
// import 'package:sciam/screens/pages/getstarted.dart';

// import '../screens/startpagee/1living.dart';

class SplashController extends GetxController {
  int _myTimer = 0;
  int get myTimer => _myTimer;

  @override
  void onInit() {
    super.onInit();
    timerPlay();
  }

  timerPlay() {
    var _splashScreenTimer;
    _splashScreenTimer =
        new Timer.periodic(new Duration(milliseconds: 1000), (timer) {
      _myTimer++;
      if (_myTimer == 3) {
        _splashScreenTimer.cancel();
        Get.to(WillPopScope(onWillPop: () async => false, child: Getstarted()));
      }
    });
  }
}
