// lib/widgets/app_version_widget.dart
import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';

class AppVersionWidget extends StatelessWidget {
  const AppVersionWidget({Key? key}) : super(key: key);

  Future<String> _getVersion() async {
    final info = await PackageInfo.fromPlatform();
    return info.version; // Only return the version, not the build number
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String>(
      future: _getVersion(),
      builder: (context, snapshot) {
        // Debug print
        if (snapshot.hasData) {
          print("App Version: ${snapshot.data}");
        }

        // Handle different snapshot states
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 6.0),
            child: Text(
              'KMH v...',
              style: const TextStyle(fontSize: 12, color: Colors.black),
              textAlign: TextAlign.center,
            ),
          );
        } else if (snapshot.hasError) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 6.0),
            child: Text(
              'KMH vError',
              style: const TextStyle(fontSize: 12, color: Colors.red),
              textAlign: TextAlign.center,
            ),
          );
        } else if (snapshot.hasData) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 6.0),
            child: Text(
              'KMH L${snapshot.data}', // This will now show "KMH v1.0.0"
              style: const TextStyle(fontSize: 12, color: Colors.black),
              textAlign: TextAlign.center,
            ),
          );
        } else {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 6.0),
            child: Text(
              'KMH vUnknown',
              style: const TextStyle(fontSize: 12, color: Colors.black),
              textAlign: TextAlign.center,
            ),
          );
        }
      },
    );
  }
}