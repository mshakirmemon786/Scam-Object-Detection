import 'dart:io';
import 'package:url_launcher/url_launcher.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:get/get.dart';
import 'package:path_provider/path_provider.dart';
import 'package:scaim_project/reusabsle/reusable.dart';
import '../../Controller/controller.dart';
import '../account/login.dart';

// import 'package:screenshot/screenshot.dart';

class description extends StatelessWidget {
  Controllerstate controller = Get.put(Controllerstate());

  final _picker = ImagePicker();

  @override
  void initState() {
    controller.updatestate();
    // super.initState();
  }

  Future<void> share() async {
    await SharePlus.instance.share(ShareParams(
      title: 'Share From Scaim App',
      text: 'Shared From Sciam App ',
      uri: Uri.parse('https://www.youtube.com'),
    ));
  }

  Future<void> shareFile() async {
    final result = await FilePicker.pickFile();
    if (result == null || result.path == null) return;

    await SharePlus.instance.share(ShareParams(
      title: 'Example share',
      text: 'Example share text',
      files: [XFile(result.path!)],
    ));
  }

  Future<void> shareScreenshot() async {
    Directory? directory;
    if (Platform.isAndroid) {
      directory = await getExternalStorageDirectory();
    } else {
      directory = await getApplicationDocumentsDirectory();
    }
    final String localPath =
        '${directory!.path}/${DateTime.now().toIso8601String()}.png';

    // await _controller.captureAndSave(localPath);

    await Future.delayed(Duration(seconds: 1));

    await SharePlus.instance.share(ShareParams(
      files: [XFile(localPath, mimeType: 'image/png')],
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.blue.shade400,
      child: SafeArea(
          child: Scaffold(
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
                                        style: TextStyle(color: Colors.black),
                                      ))),
                            ])
                  ],
                ),
              ),
              Column(
                children: [
                  ListTile(
                    leading: Icon(Icons.shopping_cart),
                    title: Text("Buy Now"),
                  ),
                  InkWell(
                    onTap: () {
                      _launchURLgoogle();
                    },
                    child: ListTile(
                      leading: Icon(Icons.photo_outlined),
                      title: Text("Related images"),
                    ),
                  ),
                  InkWell(
                    onTap: () {
                      _launchURLyoutube("https://www.youtube.com");
                    },
                    child: ListTile(
                      leading: Icon(Icons.video_file_rounded),
                      title: Text("Youtube"),
                    ),
                  ),
                ],
              ),
              // Screenshot(
              // controller: _controller,
              // child:
              ElevatedButton(
                style: ButtonStyle(
                    backgroundColor: MaterialStateProperty.all(Colors.white70),
                    foregroundColor: MaterialStateProperty.all(Colors.black)),
                onPressed: () async {
                  final res = await _picker.pickImage(source: ImageSource.gallery);
                  if (res != null) {
                    SharePlus.instance.share(ShareParams(
                      files: [XFile(res.path)],
                      subject: "share image subject"));
                  }
                },
                child: Text("share image"),
              ),

              Padding(
                padding: const EdgeInsets.only(bottom: 15),
                child: InkWell(
                    onTap: share,
                    child: reusablebtn(context, "Share", 0.75, 0.06)),
              ),
            ],
          ),
        ),
      )),
    );
  }
}

_launchURLgoogle() async {
  const url = 'https://www.google.com';
  if (await canLaunch(url)) {
    await launch(url);
  } else {
    throw 'Could not launch $url';
  }
}
_launchURLyoutube(String a) async {
  // String url = 'https://www..com';
  if (await canLaunch(a)) {
    await launch(a);
  } else {
    throw 'Could not launch $a';
  }
}
