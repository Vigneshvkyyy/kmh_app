import 'package:flutter/material.dart';
import 'package:kmh_my_app/features/home/widgets/app_version_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../auth/pages/login.dart';

class MyDrawerWidget extends StatelessWidget {
  final Map<String, dynamic> loginData;
  const MyDrawerWidget({super.key, required this.loginData});

  @override
  Widget build(BuildContext context) {
    return Drawer(
      child: SafeArea(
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
                        loginData["PhysicianVisitType"].toString().split(
                          ';',
                        )[0],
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

            // 👇 Expanded scrollable area for menu items
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: const [
                  // Add other drawer items here
                ],
              ),
            ),

            // 👇 Bottom area with version + logout
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  vertical: 16,
                  horizontal: 18,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: Colors.deepPurple.shade700,
                    width: 1.8,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.deepPurple.withOpacity(0.15),
                      blurRadius: 12,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 🔹 Logout Row
                    InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () async {
                        SharedPreferences prefs =
                            await SharedPreferences.getInstance();
                        await prefs.clear();
                        Navigator.of(context).pushAndRemoveUntil(
                          MaterialPageRoute(builder: (_) => const LoginPage()),
                          (_) => false,
                        );
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: Colors.deepPurple.shade50,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.logout,
                                color: Colors.deepPurple,
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Text(
                              "Logout",
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: Colors.deepPurple.shade700,
                              ),
                            ),
                            const Spacer(),
                            Icon(
                              Icons.arrow_forward_ios,
                              size: 16,
                              color: Colors.deepPurple.shade400,
                            ),
                          ],
                        ),
                      ),
                    ),

                    Divider(
                      thickness: 0.7,
                      height: 16,
                      color: Colors.deepPurple.shade100,
                    ),

                    // 🔹 Footer Row
                    Row(
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.info_outline,
                              size: 16,
                              color: Colors.deepPurple.shade400,
                            ),
                            const SizedBox(width: 6),
                            const AppVersionWidget(),
                          ],
                        ),
                      
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
