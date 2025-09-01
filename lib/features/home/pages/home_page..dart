// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/svg.dart';
import 'package:kmh_my_app/features/home/widgets/drawer_widget.dart';

import '../../schedule/pages/schedule_page.dart';

class HomePage extends StatefulWidget {
  final String loginId;
  final Map<String, dynamic> loginData;

  const HomePage({super.key, required this.loginId, required this.loginData});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  @override
  Widget build(BuildContext context) {
    // print("[[[[[[[[[[[[[[[ login ID${widget.loginId}");
    var size = MediaQuery.of(context).size;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.grey.shade100, // AppBar stays white
        surfaceTintColor: Colors.white, // remove Material3 tint
        elevation: 0,
        iconTheme: const IconThemeData(size: 30, color: Colors.deepPurple),
        title: Text(
          'Dr.Kamakshi Memorial Hospital',
          style: TextStyle(fontSize: 16, color: Colors.grey.shade600),
        ),
        centerTitle: true,
      ),

      drawer: MyDrawerWidget(loginData: widget.loginData),

      // backgroundColor: Colors.white,
      body: Column(
        children: [
          // SizedBox(height: size.height * 0.05),
          Container(
            margin: const EdgeInsets.all(12),
            width: double.infinity,
            height: size.height * 0.08,
            child: ElevatedButton(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => SchedulePage(
                      loginId: widget.loginId,
                      loginDatas: widget.loginData,
                    ),
                  ),
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: Colors.deepPurple,
                elevation: 5,
                splashFactory: NoSplash.splashFactory,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  // side: BorderSide(color: base.withOpacity(0.15), width: 1.5),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 16),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.start,
                children: [
                  SizedBox(
                    width: MediaQuery.of(context).size.width * 0.12,
                    height: MediaQuery.of(context).size.width * 0.12,
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.deepPurple,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Center(
                        child: SvgPicture.asset(
                          "assets/images/schedule.svg",
                          color: Colors.white,
                          width: MediaQuery.of(context).size.width * 0.07,
                          height: MediaQuery.of(context).size.width * 0.07,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(width: size.width * 0.05),
                  Text(
                    "Consultants Schedule (OP)",
                    style: TextStyle(
                      fontSize: 16,
                      color: Colors.black,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
