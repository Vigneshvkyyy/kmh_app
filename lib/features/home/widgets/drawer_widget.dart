import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../auth/pages/login.dart';

class MyDrawerWidget extends StatelessWidget {
  final Map<String, dynamic> loginData;
  const MyDrawerWidget({super.key, required this.loginData});

  @override
  Widget build(BuildContext context) {
    return Drawer(
      child: SafeArea( // 👈 fixes bottom overflow / hiding issue
        child: Column(
          children: [
            DrawerHeader(
              decoration: const BoxDecoration(color: Colors.deepPurple),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  CircleAvatar(
                    radius: 28,
                    child: Text(
                      (loginData["PhysicianName"]?.isNotEmpty ?? false)
                          ? loginData["PhysicianName"][0].toUpperCase()
                          : "?",
                      style: const TextStyle(fontSize: 20),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    loginData["PhysicianName"].toString(),
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        loginData["PhysicianVisitType"]
                                .toString()
                                .split(';')[0],
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      Text(
                        " - ${loginData["PhysicianEmpid"]}",
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // 👇 Expanded scrollable area for future menu items
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: const [
                  // Add other drawer items here
                ],
              ),
            ),

            // 👇 Logout button pinned to bottom, but now SafeArea gives padding
            ListTile(
              leading: const Icon(Icons.logout, color: Colors.black, size: 22),
              title: const Text(
                "Logout",
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              onTap: () async {
                SharedPreferences prefs =
                    await SharedPreferences.getInstance();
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
    );
  }
}
