import 'package:camera_platform_interface/src/types/camera_description.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../Controller/splashcontroller.dart';
// import 'package:green_zone_living/controller.dart/splash_controller.dart';

class Splash extends StatelessWidget {
  SplashController _splashController = Get.put(SplashController());

  @override
  Widget build(BuildContext context) {
    return GetMaterialApp(
      title: "Sciam identify the worldr",
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: Container(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.start,
            children: [
              SizedBox(
                height: MediaQuery.of(context).size.height * 0.35,
              ),
              Image.asset("assets/splash.png"),
              SizedBox(
                height: MediaQuery.of(context).size.height * 0.10,
              ),
              Text(
                "Scaim",
                style: TextStyle(
                    fontSize: 45,
                    color: Colors.blue.shade700,
                    // color: Color.fromARGB(255, 55, 150, 240),
                    fontWeight: FontWeight.bold),
              ),
              Text(
                "Identify the world",
                style: TextStyle(
                  fontSize: 30,
                  color: Colors.blue.shade600,
                  // color: Color.fromARGB(255, 55, 150, 240),
                  // fontWeight: FontWeight.bold
                ),
              )
            ],
          ),
          decoration: BoxDecoration(
              // image: DecorationImage(image: AssetImage("assets/1.png")),
              gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                Colors.blue.shade800,
                Colors.blue.shade200,
                Colors.blue.shade100,

                // Color.fromARGB(255, 255, 255, 255)
              ])),
        ),
      ),
    );
  }
}
