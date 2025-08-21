import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class UltraDoctorCard extends StatelessWidget {
  final Map<String, dynamic> consultant;
  final String location;
  final String slotDate;
  final String slotTime;

  const UltraDoctorCard({
    super.key,
    required this.consultant,
    required this.location,
    required this.slotDate,
    required this.slotTime,
  });

  @override
  Widget build(BuildContext context) {
    var size = MediaQuery.of(context).size;

    final name = consultant['ConsultantName'] ?? 'Dr. Unknown';
    final specialization = consultant['Specializations'] ?? 'Specialist';
    final OPSlotTime = consultant['OPSlotTime'] ?? 'Unknown';
    final AOPSlotTime = consultant['AOPSlotTime'] ?? 'Unknown';
    final consultationMode = consultant['ConsultationMode'] ?? 0;
    final patientCount = consultant['PatientCount'] ?? 'Unknown';
    final fee = consultant['ConsultationFee']?.toInt().toString() ?? '--';
    final status = consultant['ConsultationStatus']?.toString() ?? 'Unavailable';

    return Padding(
      padding: const EdgeInsets.all(12),
      child: Container(
        width: size.width,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: Colors.deepPurple,
            width: 1.5,
          ),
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
            _infoRow(Icons.access_time, AOPSlotTime),

            if (consultant['ConsultationStatus'] == "Deferred")
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 1),
                child: Row(
                  // mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.start,
                  children: [
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: size.width * 0.9, // Constrains the width
                      ),
                      child: _infoRow(
                        Icons.access_time_filled_rounded, 
                        OPSlotTime,
                        compact: true,
                      ),
                    ),
                    const SizedBox(width: 2),
                    Text(
                      "(C)",
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.red,
                        fontWeight: FontWeight.bold
                      ),
                    ),
                  ],
                ),
              ),

            _infoRow(Icons.currency_rupee, fee),
            _infoRow(
              consultationMode == 0 ? Icons.videocam_off : Icons.video_call,
              consultationMode == 0 ? "Direct" : "Video Call",
            ),
            _infoRow(Icons.people_outline, '$patientCount'),
            _infoRow(Icons.info_outline, status),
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