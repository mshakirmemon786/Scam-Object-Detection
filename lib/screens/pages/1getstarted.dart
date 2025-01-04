import 'package:flutter/material.dart';
import 'package:get/get.dart';
// import 'package:sciam/Controller/controller.dart';
// import 'package:sciam/screens/account/selectloginorsignup.dart';

import '../../Controller/controller.dart';
import '../../Controller/splashcontroller.dart';
import '../account/selectloginorsignup.dart';
// import 'package:green_zone_living/controller.dart/splash_controller.dart';

class Getstarted extends StatelessWidget {
  SplashController _splashController = Get.put(SplashController());
  Controllerstate controller = Get.put(Controllerstate());
  @override
  Widget build(BuildContext context) {
    return Container(
          color: Colors.blue.shade400,
      child: Scaffold(
        body: Container(
          decoration: BoxDecoration(
              gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: [
                Colors.blue.shade400,
                Colors.blue.shade50,
              ])),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.start,
            children: [
              SizedBox(
                height: MediaQuery.of(context).size.height * 0.05,
              ),
              SizedBox(
                  height: MediaQuery.of(context).size.height * 0.40,
                  child: Image.asset("assets/getstarted.png")),
              SizedBox(
                height: MediaQuery.of(context).size.height * 0.15,
              ),
              // Text(
              //   "Sciam",
              //   style: TextStyle(
              //       fontSize: 45,
              //       color: Colors.blue.shade700,
              //       // color: Color.fromARGB(255, 55, 150, 240),
              //       fontWeight: FontWeight.bold),
              // ),
              Padding(
                padding: const EdgeInsets.only(left: 12, right: 10),
                child: Text(
                  "The AI Community building the future.",
                  style: TextStyle(
                      fontSize: 25,
                      color: Color.fromARGB(255, 0, 74, 158),
                      // color: Color.fromARGB(255, 55, 150, 240),
                      fontWeight: FontWeight.bold),
                ),
              ),
              SizedBox(
                height: MediaQuery.of(context).size.height * 0.20,
              ),
              Padding(
                padding: EdgeInsets.only(right: 20),
                child: InkWell(
                  onTap: () {
                    controller.updatestate();
                    Get.to(SelectLoginorSignUp());
                  },
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(
                        "GetStarted",
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 25,
                          color: Color.fromARGB(255, 0, 74, 158),
                        ),
                      ),
                      Icon(
                        Icons.arrow_forward,
                        size: 40,
                        color: Color.fromARGB(255, 0, 74, 158),
                      ),
                    ],
                  ),
                ),
              )
            ],
          ),
        ),
      ),
    );
  }
}
