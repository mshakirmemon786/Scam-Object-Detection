import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:get/get.dart';
import 'package:scaim_project/reusabsle/reusable.dart';
import 'package:scaim_project/screens/pages/description.dart';
import 'package:permission_handler/permission_handler.dart';
import 'dart:math' as math;

import '../../screens/account/login.dart';
import 'camera.dart';
import '../tflite_engine.dart';
import 'bndbox.dart';
import 'models.dart';

class CameraHomePage extends StatefulWidget {
  final List<CameraDescription> cameras;

  CameraHomePage(this.cameras);

  @override
  _CameraHomePageState createState() => new _CameraHomePageState();
}

enum _CameraPhase { choose, loading, denied, error, ready }

class _CameraHomePageState extends State<CameraHomePage> {
  List<dynamic>? _recognitions;
  late int _imageHeight = 0;
  late int _imageWidth = 0;
  late String _model = "";

  final TfliteEngine _engine = TfliteEngine();
  List<CameraDescription> _cameras = [];
  _CameraPhase _phase = _CameraPhase.choose;
  String _message = '';
  bool _permanentlyDenied = false;

  @override
  void dispose() {
    _engine.close();
    super.dispose();
  }

  Future<void> _loadModel(String model) async {
    switch (model) {
      case yolo:
        await _engine.loadModel(
            model: "assets/camera/yolov2_tiny.tflite",
            labels: "assets/camera/yolov2_tiny.txt");
        break;
      case mobilenet:
        await _engine.loadModel(
            model: "assets/camera/mobilenet_v1_1.0_224.tflite",
            labels: "assets/camera/mobilenet_v1_1.0_224.txt");
        break;
      case posenet:
        await _engine.loadModel(
            model:
                "assets/camera/posenet_mv1_075_float_from_checkpoints.tflite");
        break;
      default:
        await _engine.loadModel(
            model: "assets/camera/ssd_mobilenet.tflite",
            labels: "assets/camera/ssd_mobilenet.txt");
    }
  }

  /// 1) load the model, 2) ask for camera permission, 3) show the camera.
  /// The camera widget (and so the frame stream) only exists after step 1.
  Future<void> onSelect(String model) async {
    setState(() {
      _model = model;
      _recognitions = null;
      _phase = _CameraPhase.loading;
      _message = 'Loading model...';
    });
    try {
      await _loadModel(model);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _phase = _CameraPhase.error;
        _message = 'Could not load the model: $e';
      });
      return;
    }
    if (!mounted) return;
    await _startCamera();
  }

  Future<void> _startCamera() async {
    setState(() {
      _phase = _CameraPhase.loading;
      _message = 'Starting camera...';
    });
    final status = await Permission.camera.request();
    if (!mounted) return;
    if (!status.isGranted) {
      setState(() {
        _phase = _CameraPhase.denied;
        _permanentlyDenied = status.isPermanentlyDenied;
        _message = 'Camera permission is needed to detect objects live.';
      });
      return;
    }
    try {
      _cameras = await availableCameras();
    } catch (e) {
      _cameras = [];
    }
    if (!mounted) return;
    if (_cameras.isEmpty) {
      setState(() {
        _phase = _CameraPhase.error;
        _message = 'No camera was found on this device.';
      });
      return;
    }
    setState(() => _phase = _CameraPhase.ready);
  }

  void _backToChooser() {
    _engine.close();
    setState(() {
      _model = "";
      _recognitions = null;
      _phase = _CameraPhase.choose;
    });
  }

  Widget _statusView() {
    final loading = _phase == _CameraPhase.loading;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      color: Colors.white,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (loading) const CircularProgressIndicator(),
          if (_phase == _CameraPhase.denied)
            const Icon(Icons.no_photography, size: 64, color: Colors.grey),
          if (_phase == _CameraPhase.error)
            const Icon(Icons.error_outline, size: 64, color: Colors.redAccent),
          const SizedBox(height: 16),
          Text(_message, textAlign: TextAlign.center),
          if (_phase == _CameraPhase.denied) ...[
            const SizedBox(height: 16),
            if (_permanentlyDenied)
              ElevatedButton(
                  onPressed: openAppSettings, child: const Text('Open settings'))
            else
              ElevatedButton(
                  onPressed: _startCamera, child: const Text('Allow camera')),
          ],
          if (!loading) ...[
            const SizedBox(height: 8),
            TextButton(onPressed: _backToChooser, child: const Text('Back')),
          ],
        ],
      ),
    );
  }

  setRecognitions(recognitions, imageHeight, imageWidth) {
    if (!mounted) return;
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
          body: _phase == _CameraPhase.choose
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
              : _phase != _CameraPhase.ready
              ? _statusView()
              : Stack(
                  children: [
                    Camera(
                      _cameras,
                      _model,
                      _engine,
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
