import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:tflite/tflite.dart';

import '../reusabsle/reusable.dart';
import '../screens/pages/description.dart';

class identificationFromGallary extends StatefulWidget {
  // const TFLiteHome({Key? key}) : super(key: key);

  @override
  _identificationFromGallaryState createState() =>
      _identificationFromGallaryState();
}

const String ssd = 'SSD MobileNet';
const String yolo = 'Tiny YOLOv2';

class _identificationFromGallaryState extends State<identificationFromGallary> {
  String _model = ssd;
  File? _image;

  double? _imageWidth;
  double? _imageHeight;

  bool _busy = false;

  List? _recognitions;

  selectFromImagePicker() async {
    var imageRaw = await ImagePicker()
        .pickImage(source: ImageSource.gallery)
        .then((value) => value!.path);

    File? image = File(imageRaw);

    if (image == null) return;
    setState(() {
      _busy = true;
    });
    predictImage(image);
  }

  void predictImage(var image) async {
    if (image == null) return;

    if (_model == yolo) {
      yolov2Tiny(image);
    } else
      ssdMobileNet(image);

    FileImage(image)
        .resolve(const ImageConfiguration())
        .addListener(ImageStreamListener((imageInfo, _) {
      setState(() {
        _imageWidth = imageInfo.image.width.toDouble();
        _imageHeight = imageInfo.image.height.toDouble();
      });
    }));

    setState(() {
      _image = image;
      _busy = false;
    });
  }

  yolov2Tiny(var image) async {
    var recognitions = await Tflite.detectObjectOnImage(
        path: image.path,
        model: "YOLO",
        threshold: 0.3,
        imageMean: 0.0,
        imageStd: 255.0,
        numResultsPerClass: 1);

    setState(() {
      _recognitions = recognitions!;
    });
  }

  List<Widget> renderBoxes(Size screen) {
    if (_recognitions == null) return [];

    if (_imageWidth == null || _imageHeight == null) return [];
    double factorX = screen.width;
    double factorY = _imageHeight! / _imageHeight! * screen.width;

    Color _blue = Colors.blue;
    return _recognitions!
        .map((re) => Positioned(
            left: re['rect']['x'] * factorX,
            top: re['rect']['y'] * factorY,
            width: re['rect']['w'] * factorX,
            height: re['rect']['h'] * factorY,
            child: Container(
              decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(
                    color: Colors.blue,
                    width: 3,
                  )),
              child: Text(
                "${re["detectedClass"]} ${(re["confidenceInClass"] * 100).toStringAsFixed(0)}%",
                style: TextStyle(background: Paint()..color = _blue),
              ),
            )))
        .toList();
  }

  ssdMobileNet(var image) async {
    var recognitions = await Tflite.detectObjectOnImage(
        path: image.path, numResultsPerClass: 1);

    setState(() {
      _recognitions = recognitions!;
    });
  }

  @override
  void initState() {
    super.initState();
    _busy = true;
    loadModel().then((val) {
      setState(() {
        _busy = false;
      });
    });
  }

  loadModel() async {
    Tflite.close();
    try {
      String? res;
      if (_model == yolo) {
        res = await Tflite.loadModel(
            model: 'assets/tflite/yolov2_tiny.tflite',
            labels: 'assets/tflite/yolov2_tiny.txt');
      } else {
        res = await Tflite.loadModel(
            model: 'assets/tflite/ssd_mobilenet.tflite',
            labels: 'assets/tflite/ssd_mobilenet.txt');
      }
      print(res);
    } on PlatformException {
      print('Failed to load the model');
    }
  }

  @override
  Widget build(BuildContext context) {
    Size size = MediaQuery.of(context).size;
    List<Widget> stackChildren = [];

    stackChildren.add(Positioned(
        left: 0.0,
        top: 0.0,
        width: size.width,
        child: _image == null
            ? Image.asset('assets/no_image.png')
            : Image.file(_image!)));

    stackChildren.addAll(renderBoxes(size));

    return Scaffold(
        // appBar: AppBar(
        //   backgroundColor: Color.fromARGB(0, 187, 222, 251),
        //   title: const Text('Object Detect By Gallary'),
        //   centerTitle: true,
        // ),
        floatingActionButton: FloatingActionButton(
          // focusColor: Color.fromARGB(255, 118, 205, 255),
          backgroundColor: Color.fromARGB(255, 118, 205, 255),
          onPressed: selectFromImagePicker,
          tooltip: 'Select image form gallery',
          child: const Icon(Icons.image),
        ),
        body: Container(
          color: Colors.blue.shade400,
          child: SafeArea(
            child: Container(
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
              child: InkWell(
                onTap: () {},
                child: Stack(
                  children: [
                    Stack(
                      children: stackChildren,
                    ),
                    Align(
                      alignment: Alignment.bottomCenter,
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 15, right: 70),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            InkWell(
                              onTap: () {
                                Get.back();
                              },
                              child: reusablebtn(
                                context,
                                "Back",
                                0.30,
                                0.06,
                              ),
                            ),
                            InkWell(
                              onTap: () {
                                Get.to(description());
                              },
                              child: reusablebtn(
                                context,
                                "Next",
                                0.30,
                                0.06,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ));
  }
}
