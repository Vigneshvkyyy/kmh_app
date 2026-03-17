import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;



class OtpApiPage extends StatefulWidget {
  const OtpApiPage({super.key});

  @override
  State<OtpApiPage> createState() => _OtpApiPageState();
}

class _OtpApiPageState extends State<OtpApiPage> {
  TextEditingController mobileController = TextEditingController(
    text: "8270558544",
  );

  String message = "Click button to get OTP";

  bool loading = false;

  Future<void> getOtp() async {
    setState(() {
      loading = true;
      message = "";
    });

    String mobileNo = mobileController.text.trim();

    final url = Uri.parse(
      "https://drkmh.net/OneApiTest/api/v2/auth/get/otp?mobileNo=$mobileNo",
    );

    try {
      final response = await http.get(url);

      if (response.statusCode == 200) {
        final jsonData = jsonDecode(response.body);

        setState(() {
          message = jsonData["data"]["infoMessage"].toString();
        });
      } else {
        setState(() {
          message = "Server Error : ${response.statusCode}";
        });
      }
    } catch (e) {
      setState(() {
        message = "Exception : $e";
      });
    }

    setState(() {
      loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("GET OTP API"), centerTitle: true),

      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            TextField(
              controller: mobileController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: "Mobile Number",
                border: OutlineInputBorder(),
              ),
            ),

            const SizedBox(height: 20),

            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: loading ? null : getOtp,
                child: loading
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text("Get OTP"),
              ),
            ),

            const SizedBox(height: 30),

            Text(
              message,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w500),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
