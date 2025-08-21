// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'login.dart';
import 'schedule_page.dart';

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
    print("[[[[[[[[[[[[[[[ login ID${widget.loginId}");
    var size = MediaQuery.of(context).size;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        iconTheme: IconThemeData(size: 30, color: Colors.deepPurple),
        title:  Text(
          'Dr.Kamakshi Memorial Hospital',
          style: TextStyle(fontSize: 16, color: Colors.grey.shade600,)
        ),
        centerTitle: true,
        elevation: 0,
      ),

      drawer: Drawer(
        child: ListView(
          children: [
            DrawerHeader(
              decoration: BoxDecoration(color: Colors.deepPurple),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  CircleAvatar(
                    child: Text(
                      (widget.loginData["PhysicianName"]?.isNotEmpty ?? false)
                          ? widget.loginData["PhysicianName"][0].toUpperCase()
                          : "?",
                    ),
                  ),

                  SizedBox(height: size.height * 0.02),
                  Text(
                    widget.loginData["PhysicianName"].toString(),
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        widget.loginData["PhysicianVisitType"].toString().split(
                          ';',
                        )[0],
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      Text(
                        " - ${widget.loginData["PhysicianEmpid"]}",
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                 
                ],
              ),
            ),
            SizedBox(height: size.height * 0.68),
            ListTile(
              leading: Icon(Icons.logout, color: Colors.black, size: 22),
              title: Row(
                // mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    "Logout",
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              onTap: () async {
                SharedPreferences prefs = await SharedPreferences.getInstance();
                await prefs.clear();
                Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(builder: (_) => const LoginPage()),
                  (_) => false,
                );
              },
            ),
          ],
        ),
      ),
      backgroundColor: Colors.grey.shade100,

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
                  Container(
                    height: 50,
                    width: 50,
                    decoration: BoxDecoration(
                      color: Colors.deepPurple,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Center(
                      child: SvgPicture.asset(
                        "assets/images/schedule.svg",
                        color: Colors.white,
                        width: 30,
                        height: 30,
                      ),
                    ),
                  ),
                  SizedBox(width: size.width * 0.05),
                   Text(
                    "Consultants Schedule (OP)",
                    style: TextStyle(fontSize: 16, color: Colors.black,fontWeight: FontWeight.bold),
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
