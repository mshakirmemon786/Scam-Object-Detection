import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:get/get.dart';
import 'package:scaim_project/reusabsle/reusable.dart';
import 'package:scaim_project/screens/pages/description.dart';
import 'package:tflite/tflite.dart';
import 'dart:math' as math;

import '../../screens/account/login.dart';
import 'camera.dart';
import 'bndbox.dart';
import 'models.dart';

class CameraHomePage extends StatefulWidget {
  final List<CameraDescription> cameras;

  CameraHomePage(this.cameras);

  @override
  _CameraHomePageState createState() => new _CameraHomePageState();
}

class _CameraHomePageState extends State<CameraHomePage> {
  List<dynamic>? _recognitions;
  late int _imageHeight = 0;
  late int _imageWidth = 0;
  late String _model = "";

  @override
  void initState() {
    // _recognitions;
    super.initState();
  }

  loadModel() async {
    String res;
    switch (_model) {
      case yolo:
        res = (await Tflite.loadModel(
          model: "assets/camera/yolov2_tiny.tflite",
          labels: "assets/camera/yolov2_tiny.txt",
        ))!;
        break;

      case mobilenet:
        res = (await Tflite.loadModel(
            model: "assets/camera/mobilenet_v1_1.0_224.tflite",
            labels: "assets/camera/mobilenet_v1_1.0_224.txt"))!;
        break;

      case posenet:
        res = (await Tflite.loadModel(
            model:
                "assets/camera/posenet_mv1_075_float_from_checkpoints.tflite"))!;
        break;

      default:
        res = (await Tflite.loadModel(
            model: "assets/camera/ssd_mobilenet.tflite",
            labels: "assets/camera/ssd_mobilenet.txt"))!;
    }
    print(res);
  }

  onSelect(model) {
    setState(() {
      _model = model;
    });
    loadModel();
  }

  setRecognitions(recognitions, imageHeight, imageWidth) {
    setState(() {
      _recognitions = recognitions;
      _imageHeight = imageHeight;
      _imageWidth = imageWidth;
    });
  }

  @override
  Widget build(BuildContext context) {
    Size screen = MediaQuery.of(context).size;
    return Container(
      color: Colors.transparent,
      child: SafeArea(
        child: Scaffold(
          body: _model == ""
              ? Container(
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
                                                  style: TextStyle(
                                                      color: Colors.black),
                                                ))),
                                      ])
                            ],
                          ),
                        ),
                        Center(
                            child: Container(
                          width: MediaQuery.of(context).size.width * 0.90,
                          height: MediaQuery.of(context).size.height * 0.40,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(10),
                            boxShadow: const [
                              BoxShadow(
                                color: Color.fromARGB(255, 222, 237, 250),
                                spreadRadius: 2.5,
                                blurRadius: 5,
                                offset: Offset(3, 4),
                              ),
                            ],
                          ),
                          child: Column(
                              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                              children: [
                                // SizedBox(
                                //   height: MediaQuery.of(context).size.height * 0.01,
                                // ),
                                Text(
                                  "Select Any Detect by Camera ",
                                  style: TextStyle(
                                      fontSize: 23,
                                      color: Color.fromARGB(255, 0, 106, 226)),
                                ),
                                InkWell(
                                  onTap: () => onSelect(ssd),
                                  child: reusablebtn(
                                      context, "SSD MOBILENET", 0.75, 0.06),
                                ),
                                InkWell(
                                  onTap: () => onSelect(yolo),
                                  child: reusablebtn(
                                      context, "TINY YOLOv2", 0.75, 0.06),
                                ),
                                InkWell(
                                  onTap: () => onSelect(mobilenet),
                                  child: reusablebtn(
                                      context, "MOBILENET", 0.75, 0.06),
                                ),
                                InkWell(
                                  onTap: () => onSelect(posenet),
                                  child: reusablebtn(
                                      context, "POSENET", 0.75, 0.06),
                                ),
                              ]),
                        )),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 20.0),
                          child: InkWell(
                              onTap: () {
                                Get.to(description());
                              },
                              child: reusablebtn(context, "Next", 0.75, 0.06)),
                        )
                      ]))
              : Stack(
                  children: [
                    Camera(
                      widget.cameras,
                      _model,
                      setRecognitions,
                    ),
                    BndBox(
                        _recognitions ?? [],
                        math.max(_imageHeight, _imageWidth),
                        math.min(_imageHeight, _imageWidth),
                        screen.height,
                        screen.width,
                        _model),
                  ],
                ),
        ),
      ),
    );
  }
}
