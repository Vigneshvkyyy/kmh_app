// // main_navigator.dart
// import 'package:flutter/material.dart';
// import 'package:kmh_my_app/features/auth/widgets/enter_pin_page.dart';
// import 'package:kmh_my_app/features/auth/widgets/pin_service.dart';
// import 'package:kmh_my_app/features/home/pages/home_page..dart';

// class MainNavigator extends StatefulWidget {
//   final String loginId;
//   final Map<String, dynamic> loginData;

//   const MainNavigator({
//     Key? key,
//     required this.loginId,
//     required this.loginData,
//   }) : super(key: key);

//   @override
//   State<MainNavigator> createState() => _MainNavigatorState();
// }

// class _MainNavigatorState extends State<MainNavigator> {
//   bool _isCheckingPin = true;
//   bool _pinRequired = false;

//   @override
//   void initState() {
//     super.initState();
//     _checkPinStatus();
//   }

//   Future<void> _checkPinStatus() async {
//     final isPinEnabled = await PinService.isPinEnabled();
    
//     if (mounted) {
//       setState(() {
//         _pinRequired = isPinEnabled;
//         _isCheckingPin = false;
//       });
//     }
//   }

//   void _onPinValidated() {
//     if (mounted) {
//       setState(() {
//         _pinRequired = false;
//       });
//     }
//   }

//   void _onPinStatusChanged() {
//     // Reload the PIN status when it changes
//     _checkPinStatus();
//   }

//   @override
//   Widget build(BuildContext context) {
//     if (_isCheckingPin) {
//       return const Scaffold(
//         body: Center(
//           child: CircularProgressIndicator(),
//         ),
//       );
//     }

//     return _pinRequired
//         ? EnterPinPage(
//             loginId: widget.loginId,
//             loginData: widget.loginData,
//             onPinValidated: _onPinValidated,
//           )
//         : HomePage(
//             loginId: widget.loginId,
//             loginData: widget.loginData,
//             onPinStatusChanged: _onPinStatusChanged,
//           );
//   }
// }