// ignore_for_file: public_member_api_docs, sort_constructors_first
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class ConsultantCardTopInfo extends StatefulWidget {
  final String selectedBranchValue;
  final List<Map<String, dynamic>> filteredConsultants;
  final DateTime? selectedDate;

  const ConsultantCardTopInfo({
    Key? key,
    required this.selectedBranchValue,
    required this.filteredConsultants,
    this.selectedDate,
  }) : super(key: key);

  @override
  State<ConsultantCardTopInfo> createState() => _ConsultantCardTopInfoState();
}

class _ConsultantCardTopInfoState extends State<ConsultantCardTopInfo>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<Offset> _slideAnimation;
  late Animation<double> _fadeAnimation;

  String formatDate(String dateStr) {
    try {
      DateTime dt = DateTime.parse(dateStr);
      return DateFormat("dd-MMM").format(dt); // 25-Aug
    } catch (e) {
      return dateStr; // fallback if parsing fails
    }
  }

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );

    _slideAnimation = Tween<Offset>(
      begin: const Offset(-1, 0), // Slide in from left
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut));

    _fadeAnimation = Tween<double>(
      begin: 0,
      end: 1,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeIn));

    _controller.forward(); // start animation
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SlideTransition(
      position: _slideAnimation,
      child: FadeTransition(
        opacity: _fadeAnimation,
        child: Container(
          margin: const EdgeInsets.only(top: 6, left: 12, right: 12),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4), // 🔹 reduced vertical padding
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                Colors.deepPurple.shade500,
                Colors.deepPurple.shade600,
              ],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
            borderRadius: BorderRadius.circular(12), // 🔹 slightly smaller radius for compact look
            boxShadow: [
              BoxShadow(
                color: Colors.deepPurple.withOpacity(0.25),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              const Icon(Icons.location_on_rounded,
                  color: Colors.white, size: 12), // 🔹 smaller icon

              const SizedBox(width: 5),

              Expanded(
                flex: 3,
                child: Text(
                  widget.selectedBranchValue,
                  style: const TextStyle(
                    fontSize: 12, // 🔹 slightly smaller text
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),

              const SizedBox(width: 10),

              const Icon(
                Icons.access_time_filled,
                size: 12, // 🔹 smaller icon
                color: Colors.white,
              ),

              const SizedBox(width: 4),

              Text(
                widget.filteredConsultants.isNotEmpty
                    ? formatDate(
                        widget.filteredConsultants[0]['OPSlotTime']
                            .toString()
                            .split(' ')[0],
                      )
                    : formatDate(widget.selectedDate.toString()),
                style: const TextStyle(
                  fontSize: 12, // 🔹 smaller text
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
