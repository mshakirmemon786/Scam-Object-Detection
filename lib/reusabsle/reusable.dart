import 'package:flutter/material.dart';
// import 'package:get/get.dart';
import 'package:scaim_project/Controller/controller.dart';

// import 'package:flutter/material.dart';
// ConnectionState controller = Get.put(Controllerstate());
TextField reusableTextield(String text, IconData icon, bool isPasswordType,
    TextEditingController controller) {
  return TextField(
      controller: controller,
      obscureText: isPasswordType,
      enableSuggestions: isPasswordType,
      autocorrect: isPasswordType,
      cursorColor: Colors.black,
      style: TextStyle(
        color: Colors.black,
      ),
      // minLines: 2,
      // maxLength: 2,
      // maxLines: 5,
      decoration: InputDecoration(
          prefixIcon: Icon(icon, color: Colors.black),
          label: Text(text),
          filled: true,
          floatingLabelBehavior: FloatingLabelBehavior.never,
          fillColor: Colors.grey.shade200,
          border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(30),
              borderSide: BorderSide(width: 0, style: BorderStyle.none))));
}

Container reusablebtn(
  BuildContext context,
  String txt,
  var width,
  var height,
) {
  return Container(
    width: MediaQuery.of(context).size.width * width,
    height: MediaQuery.of(context).size.height * height,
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
        child: Text(
      txt,
      style: TextStyle(
          fontSize: 18, color: Colors.black, fontWeight: FontWeight.bold),
    )),
  );
}

Container btn(BuildContext context, String txt) {
  return Container(
    width: MediaQuery.of(context).size.width * 0.80,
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
        child: Text(
      txt,
      style: TextStyle(
          fontSize: 18, color: Colors.black, fontWeight: FontWeight.bold),
    )),
  );
}

Column btnlink(BuildContext context, String picname, String picdetails) {
  return Column(
    children: [
      Padding(
        padding: EdgeInsets.only(top: 10, left: 10, right: 10, bottom: 10),
        // padding: const EdgeInsets.all(8.0),
        child: Text(
          "$picname",
          style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 30,
              color: Colors.blue.shade400),
        ),
      ),
      Padding(
        padding: EdgeInsets.only(top: 10, left: 10, right: 10, bottom: 10),
        child: Text(
          "$picdetails",
          style: TextStyle(
              // fontWeight: FontWeigh,
              fontSize: 25,
              color: Colors.blue.shade400),
        ),
      ),
    ],
  );
}
