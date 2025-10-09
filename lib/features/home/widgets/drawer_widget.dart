// ignore_for_file: public_member_api_docs, sort_constructors_first
import 'package:flutter/material.dart';
import 'package:kmh_my_app/core/constants/dashboard_page.dart';
import 'package:kmh_my_app/features/auth/widgets/pin_service.dart';
import 'package:kmh_my_app/features/auth/widgets/setup_pin_page.dart';
import 'package:kmh_my_app/features/home/widgets/app_version_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../auth/pages/login.dart';

class MyDrawerWidget extends StatefulWidget {
  final String loginId;
  final Map<String, dynamic> loginData;
  final VoidCallback? onPinStatusChanged;
  final GlobalKey<ScaffoldState>? scaffoldKey;

  const MyDrawerWidget({
    super.key,
    required this.loginId,
    required this.loginData,
    this.onPinStatusChanged,
    this.scaffoldKey,
  });

  @override
  State<MyDrawerWidget> createState() => _MyDrawerWidgetState();
}

class _MyDrawerWidgetState extends State<MyDrawerWidget> {
  bool isPinEnabled = false;
  bool _isProcessing = false;

  @override
  void initState() {
    super.initState();
    _loadPinStatus();
  }

  Future<void> _loadPinStatus() async {
    try {
      bool enabled = await PinService.isPinEnabled();
      if (mounted) {
        setState(() {
          isPinEnabled = enabled;
        });
      }
    } catch (e) {
      print('Error loading PIN status: $e');
    }
  }

  Future<void> _handlePinToggle(bool value) async {
    if (_isProcessing || !mounted) return;

    setState(() {
      _isProcessing = true;
    });

    try {
      if (value) {
        await _closeDrawerAndNavigateToPinSetup();
      } else {
        await _disablePin();
        widget.onPinStatusChanged?.call();

        if (widget.scaffoldKey?.currentState?.isDrawerOpen == true) {
          Navigator.of(context).pop();
        }
      }
    } catch (e) {
      print('Error in pin toggle: $e');
      if (mounted) {
        setState(() {
          _isProcessing = false;
        });
      }
    }
  }

  Future<void> _closeDrawerAndNavigateToPinSetup() async {
    if (widget.scaffoldKey?.currentState?.isDrawerOpen == true) {
      Navigator.of(context).pop();
    }

    await Future.delayed(const Duration(milliseconds: 300));

    if (!mounted) return;

    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SetupPinPage(
          isFirstTime: true,
          loginId: widget.loginId,
          loginData: widget.loginData,
        ),
      ),
    );

    if (mounted) {
      await _loadPinStatus();
      setState(() {
        _isProcessing = false;
      });

      widget.onPinStatusChanged?.call();
    }
  }

  Future<void> _disablePin() async {
    try {
      await PinService.disablePin();
      if (mounted) {
        await _loadPinStatus();
        setState(() {
          _isProcessing = false;
        });
      }
    } catch (e) {
      print('Error disabling PIN: $e');
      if (mounted) {
        setState(() {
          _isProcessing = false;
        });
      }
    }
  }

  void _handleLogout() async {
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.clear();

      if (mounted) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const LoginPage()),
          (route) => false,
        );
      }
    } catch (e) {
      print('Error during logout: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    print("Login Data in Drawer: ${widget.loginData["PhysicianName"]}");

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
                      (widget.loginData["PhysicianName"]?.isNotEmpty ?? false)
                          ? widget.loginData["PhysicianName"][0].toUpperCase()
                          : "?",
                      style: const TextStyle(fontSize: 20),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    widget.loginData["PhysicianName"].toString(),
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
                        widget.loginData["PhysicianVisitType"].toString().split(
                          ';',
                        )[0],
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      Text(
                        " - ${widget.loginData["PhysicianEmpid"]}",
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

            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  ListTile(
                    leading: const Icon(Icons.lock),
                    title: const Text(
                      'PIN Lock',
                      style: TextStyle(fontSize: 16, color: Colors.black),
                    ),
                    trailing: _isProcessing
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Transform.scale(
                            scale: 0.8,
                            child: Switch(
                              value: isPinEnabled,
                              onChanged: _handlePinToggle,
                              activeThumbColor: Colors.deepPurple,
                            ),
                          ),
                  ),
                ],
              ),
            ),
            // Add this to your app bar or settings
            TextButton(
              child: const Text(
                "Go to Dashboard",
                style: TextStyle(
                  color: Colors.deepPurple,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const DashboardPage(),
                  ),
                );
              },
            ),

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
                    InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: _handleLogout,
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
              ),
            ),
          ],
        ),
      ),
    );
  }
}
