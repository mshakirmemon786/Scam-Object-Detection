import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:scaim_project/reusabsle/reusable.dart';
// import 'package:sciam/screens/account/signup.dart';
// import 'package:sciam/screens/pages/uploadfile.dart';

import '../../Controller/controller.dart';
import '../../reusabsle/services.dart';
import '../pages/2uploadfile.dart';
import 'signup.dart';

class UserLogin extends StatelessWidget {
  // TextEditingController name = TextEditingController();
  Controllerstate controller = Get.put(Controllerstate());
  @override
  Widget build(BuildContext context) {
    return Container(
          color: Colors.blue.shade400,
      child: SafeArea(
        child: Scaffold(body: GetBuilder<Controllerstate>(builder: (_) {
          return Container(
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
            child: SingleChildScrollView(
              child: Column(
                // mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                    height: MediaQuery.of(context).size.height * 0.05,
                  ),
                  Container(
                      width: MediaQuery.of(context).size.width * 0.85,
                      child: Image.asset("assets/login.png")),
                  SizedBox(
                    height: MediaQuery.of(context).size.height * 0.05,
                  ),
                  Stack(children: [
                    Center(
                      child: Container(
                        width: MediaQuery.of(context).size.width * 0.90,
                        height: MediaQuery.of(context).size.height * 0.29,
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
                          children: [
                            SizedBox(
                              height: MediaQuery.of(context).size.height * 0.01,
                            ),
                            SizedBox(
                              height: MediaQuery.of(context).size.height * 0.05,
                              child: Text(
                                "Login as ",
                                style: TextStyle(
                                    fontSize: 23,
                                    color: Color.fromARGB(255, 0, 106, 226)),
                              ),
                            ),
                            Padding(
                                padding: const EdgeInsets.only(top: 15),
                                child: SizedBox(
                                    height:
                                        MediaQuery.of(context).size.height * 0.08,
                                    width:
                                        MediaQuery.of(context).size.width * 0.80,
                                    child: reusableTextield(
                                        "Username",
                                        Icons.mail,
                                        false,
                                        controller.signupemail))),
                            SizedBox(
                              height: MediaQuery.of(context).size.height * 0.01,
                            ),
                            SizedBox(
                              height: MediaQuery.of(context).size.height * 0.08,
                              width: MediaQuery.of(context).size.width * 0.80,
                              child: reusableTextield("Password", Icons.lock,
                                  true, controller.signuppassword),
                            ),
                            SizedBox(
                              height: MediaQuery.of(context).size.height * 0.01,
                            ),
                          ],
                        ),
                      ),
                    ),
                    Column(
                      children: [
                        SizedBox(
                            height: MediaQuery.of(context).size.height * 0.26),
                        Center(
                          child: InkWell(
                            onTap: () {
                              FirebaseAuth.instance
                                  .signInWithEmailAndPassword(
                                      email: controller.signupemail.text,
                                      password: controller.signuppassword.text)
                                  .then((value) {
                                Get.to(UploadHomePage());
                              }).onError((error, stackTrace) {
                                print("error${error.toString()}");
                              });
                            },
                            child: reusablebtn(
                        context,
                        "Login",
                        0.55,
                        0.06,
                      ),
                         
                          ),
                        ),
                      ],
                    ),
                  ]),
                  SizedBox(
                    height: MediaQuery.of(context).size.height * 0.02,
                  ),
                  SizedBox(
                    height: MediaQuery.of(context).size.height * 0.03,
                    child: Center(
                        child: Text(
                      "____________________  OR  ____________________",
                      style: TextStyle(
                        color: Colors.black,
                        // fontWeight: FontWeight.bold
                      ),
                    )),
                  ),
                  SizedBox(
                    height: MediaQuery.of(context).size.height * 0.02,
                  ),
                  InkWell(
                    onTap: () async {
                      // await FirebaseServices()
                      await FirebaseServices().signinWithGoogle();
                      Navigator.push(context,
                          MaterialPageRoute(builder: (context) => UploadHomePage()));
                    },
                    child: Container(
                      width: MediaQuery.of(context).size.width * 0.70,
                      height: MediaQuery.of(context).size.height * 0.06,
                      decoration: BoxDecoration(
                        color: Color.fromARGB(255, 118, 205, 255),
                        borderRadius: BorderRadius.circular(30),
                        boxShadow: const [
                          BoxShadow(
                            color: Color.fromARGB(76, 0, 0, 0),
                            spreadRadius: 1,
                            blurRadius: 2,
                            offset: Offset(1, 2),
                          ),
                        ],
                      ),
                      child: Center(
                          child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          Image.asset("assets/g.png"),
                          Text(
                            "Continue with Google",
                            style: TextStyle(fontSize: 17, color: Colors.black),
                          ),
                        ],
                      )),
                    ),
                  ),
                  SizedBox(
                    height: MediaQuery.of(context).size.height * 0.01,
                  ),
                  // Container(
                  //   width: MediaQuery.of(context).size.width * 0.70,
                  //   height: MediaQuery.of(context).size.height * 0.06,
                  //   decoration: BoxDecoration(
                  //     color: Colors.blue.shade500,
                  //     borderRadius: BorderRadius.circular(30),
                  //     boxShadow: const [
                  //       BoxShadow(
                  //         color: Color.fromARGB(76, 0, 0, 0),
                  //         spreadRadius: 1,
                  //         blurRadius: 2,
                  //         offset: Offset(1, 2),
                  //       ),
                  //     ],
                  //   ),
                  //   child: Center(
                  //       child: Row(
                  //     mainAxisAlignment: MainAxisAlignment.center,
                  //     children: [
                  //       Image.asset("assets/in.png"),
                  //       Text(
                  //         "Continue with Linkedin",
                  //         style: TextStyle(fontSize: 15, color: Colors.black),
                  //       ),
                  //     ],
                  //   )),
                  // ),
                  SizedBox(
                    height: MediaQuery.of(context).size.height * 0.03,
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      // SizedBox(width: MediaQuery.of(context).size.width*0.10,),
                      Text(
                        "if you don't have an account.",
                        style: TextStyle(
                            // fontWeight: FontWeight.bold,
                            color: Color.fromARGB(255, 20, 130, 255)),
                      ),
                      TextButton(
                          onPressed: () {
                            Get.to(SignUp());
                          },
                          child: Text(
                            "SignUp",
                            style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Color.fromARGB(255, 0, 106, 226)),
                          )),
                    ],
                  ),
                ],
              ),
            ),
          );
        })),
      ),
    );
  }
}
