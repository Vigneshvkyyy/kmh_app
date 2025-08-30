import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../auth/pages/login.dart';

class MyDrawerWidget extends StatelessWidget {
  final Map<String, dynamic> loginData;
  const MyDrawerWidget({super.key, required this.loginData});

  @override
  Widget build(BuildContext context) {
    var size = MediaQuery.of(context).size;
    return  Drawer(
        child: ListView(
          children: [
            DrawerHeader(
              decoration: BoxDecoration(color: Colors.deepPurple),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  CircleAvatar(
                    child: Text(
                      (loginData["PhysicianName"]?.isNotEmpty ?? false)
                          ? loginData["PhysicianName"][0].toUpperCase()
                          : "?",
                    ),
                  ),

                  SizedBox(height: size.height * 0.02),
                  Text(
                    loginData["PhysicianName"].toString(),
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
                        loginData["PhysicianVisitType"].toString().split(
                          ';',
                        )[0],
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      Text(
                        " - ${loginData["PhysicianEmpid"]}",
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
      );
  }
}