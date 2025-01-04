import 'dart:io';

import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../reusabsle/reusable.dart';
import '../../screens/pages/description.dart';

class GallaryDetailspage extends StatefulWidget {
  const GallaryDetailspage({super.key});

  @override
  State<GallaryDetailspage> createState() => _GallaryDetailspageState();
}

class _GallaryDetailspageState extends State<GallaryDetailspage> {
  PlatformFile? pickedFile;
  Future selectFile() async {
    final result = await FilePicker.platform.pickFiles();
    if (result == null) return;
    setState(() {
      pickedFile = result.files.first;
    });
  }

  Future uploadFile() async {}

  @override
  Widget build(BuildContext context) {
    return Scaffold(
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
                ])),
            child: SizedBox(
              width: MediaQuery.of(context).size.width,
              child: Stack(
                // crossAxisAlignment: CrossAxisAlignment.center,
                // mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Container(width: 200, height: 200, child: Text("
                  // $pickedFile")),
                  SizedBox(
                      width: MediaQuery.of(context).size.width,
                      child: Column(children: [
                        SizedBox(
                          height: MediaQuery.of(context).size.height * 0.15,
                        ),
                        if (pickedFile != null) ...{
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Container(
                                  child: Image.file(File(pickedFile!.path!))),
                              SizedBox(
                                height: 30,
                              ),
                              if (pickedFile!.name == "banyan_tree.png") ...{
                                btnlink(context, "Banyan Tree",
                                    "109 year old tree in Sindh Agrriculture University Tandojam"),
                                InkWell(
                                    onTap: () {
                                      _launchURLyoutube(
                                          "https://youtu.be/pmT0a1FCh1k");
                                    },
                                    child: btn(context, "Go to Youtube Link")),
                              } else if (pickedFile!.name == "christ.png") ...{
                                btnlink(context, "Christ the Redeemer",
                                    "Christ the Redeemer is an Art Deco statue of Jesus Christ in Rio de Janeiro"),
                                InkWell(
                                    onTap: () {
                                      _launchURLyoutube(
                                          "https://youtu.be/k_615AauSds");
                                    },
                                    child: btn(context, "Go to Youtube Link")),
                              } else if (pickedFile!.name ==
                                  "wall_of_china.png") ...{
                                btnlink(context, "Great Wall of China",
                                    "The Great Wall of China is a series of fortifications that were built across the historical northern borders of ancient Chinese states"),
                                InkWell(
                                    onTap: () {
                                      _launchURLyoutube(
                                          "https://youtu.be/huK1Ye5Dshg");
                                    },
                                    child: btn(context, "Go to Youtube Link")),
                              } else if (pickedFile!.name == "vivo.png") ...{
                                btnlink(context, "ViVo Y20s",
                                    "Android Smart Phone"),
                                InkWell(
                                    onTap: () {
                                      _launchURLyoutube(
                                          "https://youtu.be/-Rw1hnSMzH4");
                                    },
                                    child: btn(context, "Go to Youtube Link")),
                              } else if (pickedFile!.name == "tando.png") ...{
                                btnlink(context, "Main Gate of SAU TandoJam",
                                    "Main enterance gate of  Sindh Agrriculture University Tandojam"),
                                InkWell(
                                    onTap: () {
                                      _launchURLyoutube(
                                          "https://youtu.be/pmT0a1FCh1k");
                                    },
                                    child: btn(context, "Go to Youtube Link")),
                              } else if (pickedFile!.name == "sophia.png") ...{
                                btnlink(context, "Sophia",
                                    "most advanced human-like robot, Sophia, personifies our dreams for the future of AI"),
                                InkWell(
                                    onTap: () {
                                      _launchURLyoutube(
                                          "https://youtu.be/dMrX08PxUNY");
                                    },
                                    child: btn(context, "Go to Youtube Link")),
                              } else if (pickedFile!.name ==
                                  "shah_faisal_masjid.png") ...{
                                btnlink(context, "Shad Faisal Masque",
                                    "The Faisal Mosque is the national mosque of Pakistan, located in capital Islamabad. "),
                                InkWell(
                                    onTap: () {
                                      _launchURLyoutube(
                                          "https://youtu.be/sMKdTGY0v7M");
                                    },
                                    child: btn(context, "Go to Youtube Link")),
                              } else if (pickedFile!.name == "peacock.png") ...{
                                btnlink(context, "PeaCock",
                                    "peacock, also called peafowl basic origin and native to the Indian subcontinent"),
                                InkWell(
                                    onTap: () {
                                      _launchURLyoutube(
                                          "https://youtu.be/ovxJXZdhRdM");
                                    },
                                    child: btn(context, "Go to Youtube Link")),
                              } else if (pickedFile!.name == "ranikot.png") ...{
                                btnlink(context, "RaniKot Fort",
                                    "Ranikot Fort is a historical Talpur fort near Sann, Jamshoro District, Sindh. in Pakistan. Ranikot Fort is also known as The Great Wall of Sindh"),
                                InkWell(
                                    onTap: () {
                                      _launchURLyoutube(
                                          "https://youtu.be/7PRsCNqPesk");
                                    },
                                    child: btn(context, "Go to Youtube Link")),
                              } else if (pickedFile!.name ==
                                  "everest_mount.png") ...{
                                btnlink(context, "Mount Everest",
                                    "Mount Everest is Earth's highest mountain above sea level"),
                                InkWell(
                                    onTap: () {
                                      _launchURLyoutube(
                                          "https://youtu.be/fJWFGJr9acE");
                                    },
                                    child: btn(context, "Go to Youtube Link")),
                              } else if (pickedFile!.name == "markhor.png") ...{
                                btnlink(context, "Markhor",
                                    "The Markhor is the national animal of Pakistan"),
                                InkWell(
                                    onTap: () {
                                      _launchURLyoutube(
                                          "https://youtu.be/Fi6WpFdseaQ");
                                    },
                                    child: btn(context, "Go to Youtube Link")),
                              } else if (pickedFile!.name ==
                                  "minar-e-pakistan.png") ...{
                                btnlink(context, "Minar-e-Pakistan",
                                    "Minar E Pakistan is a tower located in Lahore, Pakistan. The tower was built between 1960 and 1968 "),
                                InkWell(
                                    onTap: () {
                                      _launchURLyoutube(
                                          "https://youtu.be/bGurLQ8GR9c");
                                    },
                                    child: btn(context, "Go to Youtube Link")),
                              } else if (pickedFile!.name == "parrot.png") ...{
                                btnlink(context, "Parrot",
                                    "Parrots are birds of all colors that usually originate from a warm habitat"),
                                InkWell(
                                    onTap: () {
                                      _launchURLyoutube(
                                          "https://youtu.be/MAygOFn4cRA");
                                    },
                                    child: btn(context, "Go to Youtube Link")),
                              } else if (pickedFile!.name == "itc.png") ...{
                                btnlink(context, "Department of ITC",
                                    "New building of  Information technology center  Sindh Agrriculture University Tandojam "),
                                InkWell(
                                    onTap: () {
                                      _launchURLyoutube(
                                          "https://youtu.be/pmT0a1FCh1k");
                                    },
                                    child: btn(context, "Go to Youtube Link")),
                              } else if (pickedFile!.name ==
                                  "deodar tree.png") ...{
                                btnlink(context, "Deodar Tree",
                                    "The Himalayan Deodar Cedar (Cedrus doedara), Pakistan's national tree"),
                                InkWell(
                                    onTap: () {
                                      _launchURLyoutube(
                                          "https://youtu.be/onLxN-gAYvA");
                                    },
                                    child: btn(context, "Go to Youtube Link")),
                              } else if (pickedFile!.name ==
                                  "machu_picchu.png") ...{
                                btnlink(context, "Machu Picchu",
                                    "Machu Picchu is a testament to the power and ingenuity of the Inca empire. Built without the use of mortar, metal tools"),
                                InkWell(
                                    onTap: () {
                                      _launchURLyoutube(
                                          "https://youtu.be/TikO_dsB3ng");
                                    },
                                    child: btn(context, "Go to Youtube Link")),
                              } else if (pickedFile!.name ==
                                  "mazar_e_quaid.png") ...{
                                btnlink(context, "Mazar-e-Quaid",
                                    "Mazar-e-Quaid, also known as Jinnah Mausoleum or the National Mausoleum",),
                                InkWell(
                                    onTap: () {
                                      _launchURLyoutube(
                                          "https://youtu.be/Rh31L83Ws7w");
                                    },
                                    child: btn(context, "Go to Youtube Link")),
                              } else if (pickedFile!.name ==
                                  "opera_house.png") ...{
                                btnlink(context, "Sydney Opera House",
                                    "The Sydney Opera House is a multi-venue performing arts centre in Sydney. Located on the foreshore of Sydney Harbour"),
                                InkWell(
                                    onTap: () {
                                      _launchURLyoutube(
                                          "https://youtu.be/QA0WMIryzZs");
                                    },
                                    child: btn(context, "Go to Youtube Link")),
                              } else if (pickedFile!.name == "chukar.png") ...{
                                btnlink(context, "Chukar",
                                    "The chukar (Alectoris chukar) is the official national bird of Pakistan"),
                                InkWell(
                                    onTap: () {
                                      _launchURLyoutube(
                                          "https://youtu.be/iVqu7kjEsrk");
                                    },
                                    child: btn(context, "Go to Youtube Link")),
                              } else if (pickedFile!.name ==
                                  "colosseum.png") ...{
                                btnlink(context, "Colosseum",
                                    "The Colosseum is an oval amphitheatre in the centre of the city of Rome"),
                                InkWell(
                                    onTap: () {
                                      _launchURLyoutube(
                                          "https://youtu.be/eJeF7hDB0UA");
                                    },
                                    child: btn(context, "Go to Youtube Link")),
                              } else if (pickedFile!.name == "gize.png") ...{
                                btnlink(context, "The Great Pyramid of Giza",
                                    "Largest of Egyptian pyramids in a complex also including temples & other Ancient artifacts"),
                                InkWell(
                                    onTap: () {
                                      _launchURLyoutube(
                                          "https://youtu.be/8VKnGdl4Q3U");
                                    },
                                    child: btn(context, "Go to Youtube Link")),
                              } else if (pickedFile!.name == "eiffel.png") ...{
                                btnlink(context, "Eiffel Tower",
                                    "The Eiffel Tower is a wrought-iron lattice tower on the Champ de Mars in Paris"),
                                InkWell(
                                    onTap: () {
                                      _launchURLyoutube(
                                          "https://youtu.be/zxmlYAgi49A");
                                    },
                                    child: btn(context, "Go to Youtube Link")),
                              } else if (pickedFile!.name == "iphone.png") ...{
                                btnlink(context, "Iphone X",
                                    "The iPhone X is a smartphone designed, developed and marketed by Apple"),
                                InkWell(
                                    onTap: () {
                                      _launchURLyoutube(
                                          "https://youtu.be/9gAcxzbuFVA");
                                    },
                                    child: btn(context, "Go to Youtube Link")),
                              } else if (pickedFile!.name ==
                                  "crop_production.png") ...{
                                btnlink(
                                    context,
                                    "Department of Crop Production",
                                    "Heart of  Sindh Agrriculture University Tandojam department of SAU Tandojam"),
                                InkWell(
                                    onTap: () {
                                      _launchURLyoutube(
                                          "https://youtu.be/pmT0a1FCh1k");
                                    },
                                    child: btn(context, "Go to Youtube Link")),
                              } else if (pickedFile!.name == "kremlin.png") ...{
                                btnlink(context, "Kremlin",
                                    "Travelers sometimes describe the Kremlin as the Eighth Wonder of the World. The historic fortress complex is the principal symbol of Russia"),
                                InkWell(
                                    onTap: () {
                                      _launchURLyoutube(
                                          "https://youtu.be/tJa5ZdhDS18");
                                    },
                                    child: btn(context, "Go to Youtube Link")),
                              } else if (pickedFile!.name == "eagle.png") ...{
                                btnlink(context, "Eagle",
                                    "Eagle is the birds of prey of the family Accipitridae"),
                                InkWell(
                                    onTap: () {
                                      _launchURLyoutube(
                                          "https://youtu.be/Yaq-Qt1TXaw");
                                    },
                                    child: btn(context, "Go to Youtube Link")),
                              } else if (pickedFile!.name == "infinix.png") ...{
                                btnlink(context, "Infinix Hot 9 play",
                                    "Android smart phone"),
                                InkWell(
                                    onTap: () {
                                      _launchURLyoutube(
                                          "https://youtu.be/fpauXwJ26qQ");
                                    },
                                    child: btn(context, "Go to Youtube Link")),
                              } else if (pickedFile!.name == "oppo.png") ...{
                                btnlink(context, "Oppo A15s",
                                    "Android smart phone"),
                                InkWell(
                                    onTap: () {
                                      _launchURLyoutube(
                                          "https://youtu.be/jklfSJ6NflY");
                                    },
                                    child: btn(context, "Go to Youtube Link")),
                              } else if (pickedFile!.name == "jasmine.png") ...{
                                btnlink(context, "Jasmine",
                                    "Jasmine was named the national flower of Pakistan"),
                                InkWell(
                                    onTap: () {
                                      _launchURLyoutube(
                                          "https://youtu.be/S_zYK-qjbq0");
                                    },
                                    child: btn(context, "Go to Youtube Link")),
                              } else ...{
                                Text("No Data Found")
                              }
                            ],
                          )
                        } else ...{
                          Image.asset('assets/no_image.png')
                        },
                      ])),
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
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: selectFile,
        child: Icon(Icons.photo),
      ),
    );

    // FloatingActionButton(
    //   onPressed: selectFile,
    //   child: Icon(Icons.photo),
    // );
  }
}

_launchURLyoutube(String url) async {
  // String url = 'https://www..com';
  if (await canLaunch(url)) {
    await launch(url);
  } else {
    throw 'Could not launch $url';
  }
}
