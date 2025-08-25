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
    // final size = MediaQuery.of(context).size;
    final slotTime =
        (widget.filteredConsultants.isNotEmpty &&
            widget.filteredConsultants[0]['OPSlotTime'] != null)
        ? widget.filteredConsultants[0]['OPSlotTime']
              .toString()
              .split(' ')
              .first
        : widget.selectedDate.toString();
    print('[[[[[[[[[[[[[[[[[[[[[[[[[[${slotTime}');
    return SlideTransition(
      position: _slideAnimation,
      child: FadeTransition(
        opacity: _fadeAnimation,
        child: Container(
          margin: const EdgeInsets.only(top: 1, left: 12, right: 12),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color:  Colors.grey,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.deepPurple.withOpacity(0.15),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.start,
            children: [
              const Icon(Icons.location_pin, color: Colors.white, size: 13),

              const SizedBox(width: 6),

              Expanded(
                flex: 3,
                child: Text(
                  widget.selectedBranchValue,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),

              const SizedBox(width: 10),

              const Icon(
                Icons.access_time,
                size: 14,
                color: Colors.white,
                weight: 2,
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

                style: TextStyle(
                  fontSize: 10,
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
