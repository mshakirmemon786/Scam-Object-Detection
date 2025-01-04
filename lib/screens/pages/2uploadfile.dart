import 'dart:math';

import 'package:camera/camera.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:scaim_project/Controller/controller.dart';
import 'package:scaim_project/main.dart';
import 'package:scaim_project/screens/account/login.dart';
import 'package:scaim_project/tflite_pages/camera/gallarydetails.dart';
import 'package:scaim_project/tflite_pages/camera/home.dart';
import 'package:scaim_project/tflite_pages/gallarydetect.dart';
import '../../tflite_pages/camera/main.dart';
// late List<CameraDescription>? cameras;

class UploadHomePage extends StatelessWidget {
  Controllerstate controller = Get.put(Controllerstate());

  // Future<Null> () async {
  //   WidgetsFlutterBinding.ensureInitialized();
  //   try {
  //     cameras = await availableCameras();
  //     // controller.updatestate();
  //   } on CameraException catch (e) {
  //     print('Error: $e.code\nError Message: $e.message');
  //   }
  //   // runApp(new CameraIdentification());
  // }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.blue.shade400,
      child: SafeArea(child: GetBuilder<Controllerstate>(builder: (_) {
        return Scaffold(
          body: Container(
              height: MediaQuery.of(context).size.height,
              width: MediaQuery.of(context).size.width,
              decoration: BoxDecoration(
                  gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                    Colors.blue.shade400,
                    Colors.blue.shade100,
                    Colors.blue.shade50,
                    Colors.white,
                    Colors.white,
                  ])),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(8.0),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        IconButton(
                            onPressed: () {
                              Get.back();
                            },
                            icon: Icon(
                              Icons.arrow_back,
                              color: Colors.white,
                              size: 35,
                            )),
                        PopupMenuButton(
                            color: Colors.blue.shade300,
                            icon: Icon(
                              Icons.more_vert,
                              color: Colors.white,
                            ),
                            itemBuilder: (context) => [
                                  PopupMenuItem(
                                      child: TextButton(
                                          onPressed: () {
                                            FirebaseAuth.instance
                                                .signOut()
                                                .then((value) {
                                              Get.to(UserLogin());
                                            });
                                          },
                                          child: Text(
                                            "Logout",
                                            style:
                                                TextStyle(color: Colors.black),
                                          ))),
                                ])
                      ],
                    ),
                  ),
                  SizedBox(
                    height: MediaQuery.of(context).size.height * 0.80,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 20),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          TextButton(
                              onPressed: () {
                                Get.to(CameraHomePage(cameras!));
                              },
                              child: Column(
                                children: [
                                  Icon(
                                    Icons.photo_camera_rounded,
                                    size: 80,
                                    color: Colors.black,
                                  ),
                                  Text("Object Detect",
                                      style: TextStyle(
                                        color: Colors.black,
                                        fontSize: 30,
                                        fontWeight: FontWeight.bold,
                                      )),
                                  Text("By Camera",
                                      style: TextStyle(
                                        color: Colors.black,
                                        fontSize: 30,
                                        fontWeight: FontWeight.bold,
                                      ))
                                ],
                              )),
                          TextButton(
                              onPressed: () {
                                Get.to(GallaryDetailspage());
                              },
                              child: Column(
                                children: [
                                  Icon(
                                    Icons.image,
                                    size: 80,
                                    color: Colors.black,
                                  ),
                                  Text("Object Detect",
                                      style: TextStyle(
                                        color: Colors.black,
                                        fontSize: 30,
                                        fontWeight: FontWeight.bold,
                                      )),
                                  Text("By Gallary",
                                      style: TextStyle(
                                        color: Colors.black,
                                        fontSize: 30,
                                        fontWeight: FontWeight.bold,
                                      ))
                                ],
                              ))
                        ],
                      ),
                    ),
                  ),
                ],
              )),
        );
      })),
    );
  }
}
