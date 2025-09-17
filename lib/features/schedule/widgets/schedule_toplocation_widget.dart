// ignore_for_file: public_member_api_docs, sort_constructors_first
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class ConsultantCardTopInfo extends StatefulWidget {
  final String selectedBranchValue;
  final List<Map<String, dynamic>> filteredConsultants;
  final DateTime? selectedDate;

  const ConsultantCardTopInfo({
    super.key,
    required this.selectedBranchValue,
    required this.filteredConsultants,
    this.selectedDate,
  });

  @override
  State<ConsultantCardTopInfo> createState() => _ConsultantCardTopInfoState();
}

class _ConsultantCardTopInfoState extends State<ConsultantCardTopInfo>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<Offset> _slideAnimation;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );

    _slideAnimation = Tween<Offset>(
      begin: const Offset(-1, 0),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut));

    _fadeAnimation = Tween<double>(
      begin: 0,
      end: 1,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeIn));

    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Robust date formatter:
  /// - Accepts DateTime, int (epoch seconds or ms), and String
  /// - Handles strings like "2025-09-16", "16-Sep-2025", "16-Sep" (adds current year)
  /// - Tries several common patterns before falling back to returning the original value as string
  String formatDate(dynamic value) {
    if (value == null) return '-';

    DateTime? dt;

    try {
      // Already a DateTime
      if (value is DateTime) {
        dt = value;
      }
      // Integer epoch (seconds or milliseconds)
      else if (value is int) {
        // If value looks like seconds (<= 10 digits) convert to ms.
        final absVal = value.abs();
        if (absVal < 10000000000) {
          dt = DateTime.fromMillisecondsSinceEpoch(value * 1000);
        } else {
          dt = DateTime.fromMillisecondsSinceEpoch(value);
        }
      }
      // String input - try multiple strategies
      else if (value is String) {
        String s = value.trim();
        // keep only first token (drop time-of-day if present)
        s = s.split(' ').first;

        // If format is like "16-Sep" (no year) append current year
        final dayMonthRegex = RegExp(r'^\d{1,2}-[A-Za-z]{3}$'); // e.g. 16-Sep
        if (dayMonthRegex.hasMatch(s)) {
          final withYear = '$s-${DateTime.now().year}'; // 16-Sep-2025
          try {
            dt = DateFormat('dd-MMM-yyyy').parseStrict(withYear);
          } catch (_) {
            // ignore and continue to other attempts
          }
        }

        // Try ISO parse first
        dt ??= DateTime.tryParse(s);

        // Try several common patterns
        if (dt == null) {
          final patterns = <String>[
            "dd-MMM-yyyy",
            "dd/MM/yyyy",
            "dd-MM-yyyy",
            "dd MMM yyyy",
            "yyyy-MM-dd",
            "yyyy-MM-dd'T'HH:mm:ss",
            "yyyy-MM-dd'T'HH:mm:ss.SSS",
          ];
          for (final p in patterns) {
            try {
              dt = DateFormat(p).parseStrict(s);
              break;
            } catch (_) {
              // try next
            }
          }
        }
      }
    } catch (_) {
      dt = null;
    }

    if (dt == null) {
      // final fallback: return the original value as string (so we never throw)
      return value.toString();
    }

    // desired display format
    return DateFormat('dd-MMM').format(dt);
  }

  @override
  Widget build(BuildContext context) {
    final dynamic slotValue = widget.filteredConsultants.isNotEmpty
        ? widget.filteredConsultants[0]['OPSlotTime']
        : null;

    final String displayDate = slotValue != null
        ? formatDate(slotValue)
        : (widget.selectedDate != null
            ? DateFormat('dd-MMM').format(widget.selectedDate!)
            : '-');

    return SlideTransition(
      position: _slideAnimation,
      child: FadeTransition(
        opacity: _fadeAnimation,
        child: Container(
          margin: const EdgeInsets.only(top: 6, left: 12, right: 12),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                Colors.deepPurple.shade500,
                Colors.deepPurple.shade600,
              ],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
            borderRadius: BorderRadius.circular(12),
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
                  color: Colors.white, size: 14),
              const SizedBox(width: 8),
              Expanded(
                flex: 3,
                child: Text(
                  widget.selectedBranchValue,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 12),
              const Icon(
                Icons.access_time_filled,
                size: 14,
                color: Colors.white,
              ),
              const SizedBox(width: 6),
              Text(
                displayDate,
                style: const TextStyle(
                  fontSize: 13,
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
