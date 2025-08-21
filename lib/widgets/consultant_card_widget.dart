// consultant_card.dart
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:marquee/marquee.dart';

class ConsultantCard extends StatelessWidget {
  final Map<String, dynamic> consultant;
  final Size size;
  final String searchQuery;
  final VoidCallback onTap;
  final DateTime selectedDate;

  const ConsultantCard({
    super.key,
    required this.consultant,
    required this.size,
    required this.searchQuery,
    required this.onTap,
    required this.selectedDate,
  });

  @override
  Widget build(BuildContext context) {
    // var size = MediaQuery.of(context).size;
    // final screenWidth = MediaQuery.of(context).size.width;
    // final screenHeight = MediaQuery.of(context).size.height;
    final c = consultant;
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        height: size.height * 0.15,
        child: Card(
          color: Colors.grey.shade100,
          clipBehavior: Clip.hardEdge,
          margin: EdgeInsets.symmetric(
            vertical:
                MediaQuery.of(context).size.height * 0.005, // ~0.5% height
            horizontal: MediaQuery.of(context).size.width * 0.02, // ~2% width
          ),
          elevation: 5,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal:
                  MediaQuery.of(context).size.width * 0.03, // 3% of width
              vertical:
                  MediaQuery.of(context).size.height * 0.015, // 2% of height
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(width: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    // Gender Icon
                    c['Gender'].toString().toLowerCase() == 'm'
                        ? SvgPicture.asset(
                            'assets/images/doctor-male.svg',
                            height: 16,
                            color: Colors.deepPurple,
                          )
                        : SvgPicture.asset(
                            'assets/images/doctor-female.svg',
                            height: 16,
                            color: Colors.deepPurple,
                          ),

                    SizedBox(width: size.width * 0.02),

                    // Doctor name
                    // Replace the name section in your Row with this:
                    Expanded(
                      child: (c['ConsultantName']?.toString().length ?? 0) > 23
                          ? Container(
                              height: size.height * 0.035,
                              alignment: Alignment.centerRight,
                              child: Marquee(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                text: c['ConsultantName'] ?? 'N/A',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: Colors.black,
                                  fontWeight: FontWeight.w500,
                                ),
                                velocity: 30,
                                blankSpace: 30,
                                pauseAfterRound: Duration(milliseconds: 800),
                              ),
                            )
                          : _highlightMatch(
                              c['ConsultantName'] ?? 'N/A',
                              searchQuery,
                              baseColor: Colors.black,
                            ),
                    ),
                    SizedBox(width: size.width * 0.08),

                    // Fee aligned right
                    Text(
                      "₹${c['ConsultationFee']?.toInt() ?? '--'}",
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),

                SizedBox(height: size.height * 0.008),
                Row(
                  children: [
                    SvgPicture.asset(
                      'assets/images/stethoscope.svg',
                      color: Colors.grey,
                      height: 16,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: (c['Specializations'].toString().length > 37)
                          ? Container(
                              height: size.height * 0.03,
                              alignment: Alignment.centerLeft,
                              child: Marquee(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                text: c['Specializations']
                                    .toString()
                                    .replaceAll(RegExp(r"amp;"), "")
                                    .replaceAll(RegExp(r"~"), ", "),
                                style: TextStyle(
                                  color: Colors.grey.shade700,
                                  fontWeight: FontWeight.w500,
                                  fontSize: 14,
                                ),
                                blankSpace: 30,
                                velocity: 30,
                              ),
                            )
                          : _highlightMatch(
                              c['Specializations']
                                  .toString()
                                  .replaceAll(RegExp(r"amp;"), "")
                                  .replaceAll(RegExp(r"~"), ", "),
                              searchQuery,
                              baseColor: Colors.grey.shade600,
                            ),
                    ),
                    SizedBox(width: size.width * 0.01),

                    SizedBox(width: size.width * 0.05),
                    if (((c['ConsultationStatus'] ?? '')
                                .toString()
                                .toLowerCase() !=
                            'assigned') &&
                        ((c['ConsultationStatus'] ?? '')
                                .toString()
                                .toLowerCase() !=
                            'not arrived'))
                      Text(
                        c['ConsultationStatus'] ?? '',
                        style: TextStyle(
                          color: () {
                            final status = c['ConsultationStatus']
                                ?.toString()
                                .toLowerCase();
                            if (status == 'cancelled' || status == 'leave') {
                              return Colors.red;
                            } else if (status == 'deferred') {
                              return Colors.red; // 🔶 set custom color here
                            } else {
                              return Colors.grey.shade600;
                            }
                          }(),
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                  ],
                ),
                SizedBox(height: size.height * 0.008),
                Row(
                  children: [
                    const Icon(
                      Icons.access_time_rounded,
                      size: 16,
                      color: Colors.grey,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        c['OPSlotTime']
                                ?.toString()
                                .split(' ')
                                .skip(1)
                                .join(' ') ??
                            '--',
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.grey.shade700,
                          fontWeight: FontWeight.w600,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Row(
                      children: [
                        if (c['ConsultationMode'] == 1)
                          const Icon(
                            Icons.video_call,
                            size: 14,
                            color: Colors.red,
                          ),
                        const SizedBox(width: 6),
                        Text(
                          "PC: ${c['PatientCount'] ?? '0'}",
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Helper method for text highlighting
  Text _highlightMatch(String source, String query, {Color? baseColor}) {
    if (query.isEmpty) {
      return Text(
        source,
        style: TextStyle(
          color: baseColor ?? Colors.black,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
      );
    }

    final lowerSource = source.toLowerCase();
    final lowerQuery = query.toLowerCase();
    final startIndex = lowerSource.indexOf(lowerQuery);

    if (startIndex < 0) {
      return Text(
        source,
        style: TextStyle(
          color: baseColor ?? Colors.black,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
      );
    }

    final endIndex = startIndex + query.length;
    return Text.rich(
      TextSpan(
        style: TextStyle(
          color: baseColor ?? Colors.black,
          fontSize: 15,
          fontWeight: FontWeight.w900,
        ),
        children: [
          TextSpan(text: source.substring(0, startIndex)),
          TextSpan(
            text: source.substring(startIndex, endIndex),
            style: TextStyle(
              color: Colors.black,
              backgroundColor: Colors.grey.shade500,
              fontWeight: FontWeight.bold,
            ),
          ),
          TextSpan(text: source.substring(endIndex)),
        ],
      ),

      maxLines: 1,
      overflow: TextOverflow.fade,
    );
  }
}
