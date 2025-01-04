import 'package:flutter/material.dart';
import 'package:get/get.dart';

class Controllerstate extends GetxController {
  updatestate() {
    update();
  }

  final TextEditingController _loginusername = TextEditingController();
  final TextEditingController _loginpassword = TextEditingController();
  final TextEditingController _signupfirstname = TextEditingController();
  final TextEditingController _signuplastname = TextEditingController();
  final TextEditingController _signupusername = TextEditingController();
  final TextEditingController _signupemail = TextEditingController();
  final TextEditingController _signuppassword = TextEditingController();

  TextEditingController get loginusername => _loginusername;
  TextEditingController get loginpassword => _loginpassword;
  TextEditingController get signupfirstname => _signupfirstname;
  TextEditingController get signuplastname => _signuplastname;
  TextEditingController get signupusername => _signupusername;
  TextEditingController get signupemail => _signupemail;
  TextEditingController get signuppassword => _signuppassword;
}
