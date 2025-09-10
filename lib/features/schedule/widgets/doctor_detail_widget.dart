import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

class DoctorDetailsWidget extends StatelessWidget {
  final Map<String, dynamic> consultant;
  final String location;
  final String slotDate;
  final String slotTime;
  final String? editedBy;

  const DoctorDetailsWidget({
    super.key,
    required this.consultant,
    required this.location,
    required this.slotDate,
    required this.slotTime,
    this.editedBy,
  });

  /// 🔹 Helper to parse duration (supports integer, decimal, and hh:mm formats)
  int _parseDuration(dynamic rawDuration) {
    if (rawDuration == null) return 60; // default 1 hr

    final durationStr = rawDuration.toString().trim();

    // Case 1: colon format (e.g., "1:30" = 1 hr 30 mins)
    if (durationStr.contains(":")) {
      final parts = durationStr.split(":");
      final hours = int.tryParse(parts[0]) ?? 0;
      final minutes = int.tryParse(parts[1]) ?? 0;
      return hours * 60 + minutes;
    }

    // Case 2: decimal format (e.g., 1.5 = 1 hr 30 mins)
    if (durationStr.contains(".")) {
      final value = double.tryParse(durationStr) ?? 0;
      return (value * 60).round();
    }

    // Case 3: plain integer hours (e.g., "2" = 120 mins)
    final hours = int.tryParse(durationStr) ?? 1;
    return hours * 60;
  }

  /// 🔹 Format time range based on start + duration
  String _formatTimeRange(String timeString, dynamic rawDuration) {
    try {
      String startTime = timeString.contains('-')
          ? timeString.split('-')[0].trim()
          : timeString.trim();

      final timeFormat = DateFormat('h:mma');
      final parsedTime = timeFormat.parse(startTime.toLowerCase());

      final durationInMinutes = _parseDuration(rawDuration);
      final endTime = parsedTime.add(Duration(minutes: durationInMinutes));

      final displayFormat = DateFormat('h:mm a');
      return '${displayFormat.format(parsedTime)}-${displayFormat.format(endTime)}';
    } catch (e) {
      return timeString; // fallback
    }
  }

  @override
  Widget build(BuildContext context) {
    // print("-----------------------------------------------${location}");
    var size = MediaQuery.of(context).size;

    final name = consultant['ConsultantName'] ?? 'Dr. Unknown';
    final specialization = consultant['Specializations'] ?? 'Specialist';
    final OPSlotTime = consultant['OPSlotTime'] ?? 'Unknown';
    final AOPSlotTime = consultant['AOPSlotTime'] ?? 'Unknown';
    final consultationMode = consultant['ConsultationMode'] ?? 0;
    final patientCount = consultant['PatientCount'] ?? 'Unknown';
    final fee = consultant['ConsultationFee']?.toInt().toString() ?? '--';
    final status =
        consultant['ConsultationStatus']?.toString() ?? 'Unavailable';
    final duration = consultant['Duration'] ?? 1.0;

    final formattedOPTime = _formatTimeRange(OPSlotTime, duration);
    final formattedAOPTime = _formatTimeRange(AOPSlotTime, duration);

    final showStatus = ["Deferred", "Leave", "Cancelled"].contains(status);

    //==============================================
    final updatedBy = consultant['UpdatedBy'] ?? 'Unknown';

    final updatedOn = consultant['UpdatedOn'] ?? 'Unknown';

    String formattedTime = "Unknown";

    if (updatedOn != "Unknown") {
      try {
        // Parse the string to DateTime
        final dateTime = DateFormat("dd-MM-yyyy HH:mm:ss").parse(updatedOn);

        // Format to AM/PM
        formattedTime = DateFormat("dd-MM-yyyy hh:mm:ss a").format(dateTime);
        // Example output: 02-09-2025 02:18:18 PM
      } catch (e) {
        formattedTime = "Invalid Date";
      }
    }

    print('1111111111111111111111111111111111111${consultant['UpdatedBy']}');
    print("222222222222222222222222222222222222${consultant['UpdatedOn']}");

    return Padding(
      padding: const EdgeInsets.all(12),
      child: Container(
        width: size.width,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: Colors.deepPurple, width: 1.5),
          boxShadow: [
            BoxShadow(
              color: Colors.deepPurple.withOpacity(0.1),
              blurRadius: 10,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Center(
              child: Column(
                children: [
                  Text(
                    name,
                    style: GoogleFonts.poppins(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    specialization
                        .toString()
                        .replaceAll(RegExp(r"amp;"), "")
                        .replaceAll(RegExp(r"~"), ", "),
                    style: GoogleFonts.poppins(
                      fontSize: 15,
                      fontWeight: FontWeight.w400,
                      color: Colors.grey[700],
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            _infoRow(Icons.location_on_outlined, location),
            _infoRow(Icons.access_time, formattedAOPTime),

            if (consultant['ConsultationStatus'] == "Deferred")
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 1),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.start,
                  children: [
                    ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: size.width * 0.9),
                      child: _infoRow(
                        Icons.access_time_filled_rounded,
                        formattedOPTime,
                        compact: true,
                      ),
                    ),
                    const SizedBox(width: 2),
                    const Text(
                      "(C)",
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.red,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),

            _infoRow(Icons.currency_rupee, fee),
            _infoRow(
              consultationMode == 0
                  ? Icons.videocam_off_outlined
                  : Icons.video_call,
              consultationMode == 0 ? "Direct" : "Video Call",
            ),
            _infoRow(Icons.people_outline, '$patientCount'),

            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.info_outline,
                        color: Colors.deepPurple,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        status,
                        style: GoogleFonts.poppins(
                          color: Colors.black87,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (showStatus)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.mode_edit_outline_outlined,
                      color: Colors.deepPurple,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    if (updatedBy != null && updatedBy!.isNotEmpty)
                      Expanded(
                        // let text use remaining space
                        child: Wrap(
                          spacing: 4, // gap between words
                          runSpacing: 2, // gap between lines
                          children: [
                            Text(
                              "$updatedBy",
                              style: GoogleFonts.poppins(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: Colors.black,
                              ),
                            ),
                            Text(
                              "- ($formattedTime)",
                              style: GoogleFonts.poppins(
                                fontSize: 10, 
                                fontWeight: FontWeight.w500,
                                color: Colors.grey[700],
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _infoRow(IconData icon, String value, {bool compact = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: Colors.deepPurple, size: 20),
          const SizedBox(width: 10),
          if (compact)
            Flexible(
              child: Text(
                value,
                style: GoogleFonts.poppins(
                  color: Colors.black87,
                  fontWeight: FontWeight.w500,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            )
          else
            Expanded(
              child: Text(
                value,
                style: GoogleFonts.poppins(
                  color: Colors.black87,
                  fontWeight: FontWeight.w500,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ],
      ),
    );
  }
}
