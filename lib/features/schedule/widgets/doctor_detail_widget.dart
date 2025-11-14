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

  /// 🔹 Parse duration (supports hh:mm, decimal, or integer hours)
  int _parseDuration(dynamic rawDuration) {
    if (rawDuration == null) return 60;
    final durationStr = rawDuration.toString().trim();

    if (durationStr.contains(":")) {
      final parts = durationStr.split(":");
      final hours = int.tryParse(parts[0]) ?? 0;
      final minutes = int.tryParse(parts[1]) ?? 0;
      return hours * 60 + minutes;
    }

    if (durationStr.contains(".")) {
      final value = double.tryParse(durationStr) ?? 0;
      return (value * 60).round();
    }

    final hours = int.tryParse(durationStr) ?? 1;
    return hours * 60;
  }

  /// 🔹 Robust date parser that tries multiple formats
  DateTime _parseDateSafe(dynamic value) {
    if (value == null) return DateTime.now();

    final s = value.toString().trim();
    if (s.isEmpty || s.toLowerCase() == "unknown" || s == "-") {
      return DateTime.now();
    }

    try {
      if (value is DateTime) return value;

      if (value is int) {
        return value < 10000000000
            ? DateTime.fromMillisecondsSinceEpoch(value * 1000)
            : DateTime.fromMillisecondsSinceEpoch(value);
      }

      // Case: only day number
      if (RegExp(r'^\d{1,2}$').hasMatch(s)) {
        final now = DateTime.now();
        return DateTime(now.year, now.month, int.parse(s));
      }

      // Case: "16-Sep"
      if (RegExp(r'^\d{1,2}-[A-Za-z]{3}$').hasMatch(s)) {
        final currentYear = DateTime.now().year;
        return DateFormat('dd-MMM-yyyy').parse('$s-$currentYear');
      }

      // 🔹 Try multiple common patterns
      final patterns = [
        "dd-MM-yyyy HH:mm:ss",
        "dd-MM-yyyy HH:mm",
        "dd/MM/yyyy HH:mm:ss",
        "dd/MM/yyyy HH:mm",
        "yyyy-MM-dd HH:mm:ss",
        "yyyy-MM-dd HH:mm",
        "dd-MMM-yyyy HH:mm:ss",
        "dd-MMM-yyyy HH:mm",
        "dd-MM-yyyy",
        "dd/MM/yyyy",
        "yyyy-MM-dd",
        "dd-MMM-yyyy",
        "dd MMM yyyy",
        "h:mma",
        "h:mm a",
        "HH:mm",
      ];

      for (final p in patterns) {
        try {
          return DateFormat(s).parse(p);
        } catch (_) {}
      }

      // Last fallback
      return DateTime.parse(s);
    } catch (_) {
      return DateTime.now();
    }
  }

  /// 🔹 Format time range like "16-Sep 8:00AM-4:00PM"
  String _formatTimeRange(String timeString, dynamic rawDuration) {
    try {
      if (timeString.isEmpty || timeString.toLowerCase() == "unknown") {
        return "Not Available";
      }

      if (timeString.contains('-')) {
        // Clean up multiple spaces
        final cleaned = timeString.replaceAll(RegExp(r'\s+'), ' ').trim();

        // Example: "16-Sep 8:00AM-4:00PM"
        final parts = cleaned.split(RegExp(r'\s+'));
        if (parts.isNotEmpty) {
          final datePart = parts[0]; // "16-Sep"
          final times = cleaned
              .substring(datePart.length)
              .trim(); // "8:00AM-4:00PM"

          final timeRange = times.split('-');
          if (timeRange.length == 2) {
            final startTimeStr = timeRange[0].trim();
            final endTimeStr = timeRange[1].trim();
            final year = DateTime.now().year;

            if (datePart.contains(RegExp(r'[A-Za-z]'))) {
              // Format: "16-Sep"
              final start = DateFormat(
                "dd-MMM-yyyy h:mma",
              ).parse("$datePart-$year $startTimeStr");
              final end = DateFormat(
                "dd-MMM-yyyy h:mma",
              ).parse("$datePart-$year $endTimeStr");
              return "$datePart | ${DateFormat('h:mm a').format(start)} - ${DateFormat('h:mm a').format(end)}";
            } else {
              // Format: "16-09"
              final start = DateFormat(
                "dd-MM-yyyy h:mma",
              ).parse("$datePart-$year $startTimeStr");
              final end = DateFormat(
                "dd-MM-yyyy h:mma",
              ).parse("$datePart-$year $endTimeStr");
              final formattedDate = DateFormat('dd-MMM').format(start);
              return "$formattedDate | ${DateFormat('h:mm a').format(start)} - ${DateFormat('h:mm a').format(end)}";
            }
          }
        }
      }

      final parsedTime = _parseDateSafe(timeString);
      final durationInMinutes = _parseDuration(rawDuration);
      final endTime = parsedTime.add(Duration(minutes: durationInMinutes));

      return '${DateFormat('h:mm a').format(parsedTime)}-${DateFormat('h:mm a').format(endTime)}';
    } catch (_) {
      return "Not Available";
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    final name = consultant['ConsultantName'] ?? '-';
    final specialization = consultant['Specializations'] ?? '-';
    final OPSlotTime = consultant['OPSlotTime'] ?? '-';
    final AOPSlotTime = consultant['AOPSlotTime'] ?? '-';
    final consultationMode = consultant['ConsultationMode'] ?? "-";
    final patientCount = consultant['PatientCount'] ?? 'Unknown';
    final fee = consultant['ConsultationFee']?.toInt().toString() ?? '-';
    final status = consultant['ConsultationStatus']?.toString() ?? '-';
    final duration = consultant['Duration'] ?? 1.0;

    final formattedOPTime = _formatTimeRange(OPSlotTime, duration);
    final formattedAOPTime = _formatTimeRange(AOPSlotTime, duration);

    final showStatus = ["Deferred", "Leave", "Cancelled"].contains(status);

    final updatedBy = consultant['UpdatedBy']?.toString() ?? 'Unknown';
    final updatedOn = consultant['UpdatedOn'];

    final statusCode = consultant['ConsultationStatusCode']?.toString() ?? '-';

    final dt = _parseDateSafe(updatedOn);
    final formattedTime = DateFormat("dd-MM-yyyy hh:mm:ss a").format(dt);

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
            if (status == "Deferred")
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 1),
                child: Row(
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
                  const Icon(
                    Icons.info_outline,
                    color: Colors.deepPurple,
                    size: 20,
                  ),
                  const SizedBox(width: 10),

                  // ✅ Show prefix only when available
                  if (status == "Deferred")
                    Text(
                      statusCode == "0"
                          ? ""
                          : statusCode == "1"
                          ? "Check In "
                          : statusCode == "2"
                          ? "Check Out "
                          : "",
                      style: GoogleFonts.poppins(
                        color: Colors.black,
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),

                  // ✅ Show Deferred conditionally
                  Text(
                    status.toLowerCase() == 'deferred'
                        ? (statusCode == "0" ? "Deferred" : "(Deferred)")
                        : status,
                    style: GoogleFonts.poppins(
                      color: Colors.red,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),

            if (showStatus && updatedBy.isNotEmpty)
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
                    Expanded(
                      child: Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: updatedBy,
                              style: GoogleFonts.poppins(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: Colors.black,
                              ),
                            ),
                            TextSpan(
                              text: "  - ($formattedTime)", // space before dash
                              style: GoogleFonts.poppins(
                                fontSize: 10,
                                fontWeight: FontWeight.w500,
                                color: Colors.grey[700],
                              ),
                            ),
                          ],
                        ),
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
