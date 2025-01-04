import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:scaim_project/reusabsle/reusable.dart';
import 'package:scaim_project/screens/account/signup.dart';
// import 'package:sciam/screens/account/signup.dart';

import 'login.dart';

class SelectLoginorSignUp extends GetView<GetxController> {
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
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                  // width: MediaQuery.of(context).size.width * 0.10,
                  // height: MediaQuery.of(context).size.height * 0.50,
                  width: MediaQuery.of(context).size.width,
                  child: Image.asset("assets/login.png")),
              SizedBox(
                height: MediaQuery.of(context).size.height * 0.10,
              ),
              Container(
                width: MediaQuery.of(context).size.width * 0.90,
                height: MediaQuery.of(context).size.height * 0.30,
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
                    Padding(
                      padding: const EdgeInsets.only(top: 10.0),
                      child: Text(
                        "Select Login Or SignUp",
                        style: TextStyle(
                            fontSize: 23, color: Color.fromARGB(255, 0, 74, 158)),
                      ),
                    ),
                    SizedBox(
                      height: MediaQuery.of(context).size.height * 0.05,
                    ),
                    InkWell(
                      onTap: () {
                        Get.to(UserLogin());
                      },
                      child: reusablebtn(
                        context,
                        "Login",
                        0.65,
                        0.06,
                        // Color.fromARGB(255, 118, 205, 255),
                      ),
                      // child: Container(
                      //   width: MediaQuery.of(context).size.width * 0.50,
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
                      //       child: Text(
                      //     "Login",
                      //     style: TextStyle(fontSize: 18, color: Colors.black),
                      //   )),
                      // ),
                    ),
                    SizedBox(
                      height: MediaQuery.of(context).size.height * 0.03,
                    ),
                    InkWell(
                      onTap: () {
                        Get.to(SignUp());
                      },
                      child: reusablebtn(
                        context,
                        "Sign Up",
                        0.65,
                        0.06,
                      ),
                      // child: Container(
                      //   width: MediaQuery.of(context).size.width * 0.50,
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
                      //       child: Text(
                      //     "SignUp",
                      //     style: TextStyle(fontSize: 18, color: Colors.black),
                      //   )),
                      // ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: MediaQuery.of(context).size.height * 0.20),
            ],
          ),
        )),
      ),
    );
  }
}
