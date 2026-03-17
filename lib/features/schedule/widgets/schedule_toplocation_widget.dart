// ignore_for_file: public_member_api_docs, sort_constructors_first, deprecated_member_use
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../widgets/consultant_filter_dialog.dart';

class ConsultantCardTopInfo extends StatefulWidget {
  final String selectedBranchValue;
  final List<Map<String, dynamic>> filteredConsultants;
  final DateTime? selectedDate;
  final String searchQuery;
  final Set<FilterType> statusFilters;
  final FilterType modeFilter;
  final List<Map<String, dynamic>> allConsultants;
  final VoidCallback onFilterApplied;

  const ConsultantCardTopInfo({
    super.key,
    required this.selectedBranchValue,
    required this.filteredConsultants,
    this.selectedDate,
    required this.searchQuery,
    required this.statusFilters,
    required this.modeFilter,
    required this.allConsultants,
    required this.onFilterApplied,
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

    // desired display format - Month abbreviation followed by day (e.g., "Dec-18")
    return DateFormat('MMM-dd').format(dt);
  }

  // Helper method to apply filter logic locally
  List<Map<String, dynamic>> _applyFilterLogic({
    required List<Map<String, dynamic>> consultants,
    required String query,
    required Set<FilterType> statusFilters,
    required FilterType modeFilter,
  }) {
    final searchQuery = query.toLowerCase();

    return consultants.where((c) {
      final name = (c['ConsultantName'] ?? '').toString().toLowerCase();
      final speciality = (c['Specializations'] ?? '').toString().toLowerCase();
      final rawStatus = (c['ConsultationStatus'] ?? '')
          .toString()
          .toLowerCase();
      final normalizedStatus = rawStatus.replaceAll(RegExp(r'\s+|-|_'), '');

      final matchesSearch =
          searchQuery.isEmpty ||
          name.contains(searchQuery) ||
          speciality.contains(searchQuery);

      bool matchesStatus = true;
      bool matchesMode = true;

      // Status filter logic - check if any selected status matches
      if (!statusFilters.contains(FilterType.all)) {
        matchesStatus = false;
        for (var statusFilter in statusFilters) {
          switch (statusFilter) {
            case FilterType.leave:
              if (normalizedStatus.contains('leave')) {
                matchesStatus = true;
              }
              break;
            case FilterType.cancelOp:
              if (normalizedStatus.contains('cancel')) {
                matchesStatus = true;
              }
              break;
            case FilterType.deferred:
              if (normalizedStatus.contains('deferred')) {
                matchesStatus = true;
              }
              break;
            default:
              matchesStatus = true;
          }
          if (matchesStatus) break; // Break early if any status matches
        }
      }

      // Mode filter logic
      if (modeFilter != FilterType.all) {
        final mode = c['ConsultationMode']?.toString();
        switch (modeFilter) {
          case FilterType.direct:
            matchesMode = (mode == '0');
            break;
          case FilterType.videoCall:
            matchesMode = (mode == '1');
            break;
          default:
            matchesMode = true;
        }
      }

      return matchesSearch && matchesStatus && matchesMode;
    }).toList();
  }

  // Get filtered count based on current filters
  int _getFilteredCount() {
    return _applyFilterLogic(
      consultants: widget.allConsultants,
      query: widget.searchQuery,
      statusFilters: widget.statusFilters,
      modeFilter: widget.modeFilter,
    ).length;
  }

  // Get total count
  int _getTotalCount() {
    return widget.allConsultants.length;
  }

  // Check if any filter is active
  bool get _isFilterActive {
    return !widget.statusFilters.contains(FilterType.all) ||
        widget.modeFilter != FilterType.all ||
        widget.searchQuery.isNotEmpty;
  }

  @override
  Widget build(BuildContext context) {
    final dynamic slotValue = widget.filteredConsultants.isNotEmpty
        ? widget.filteredConsultants[0]['OPSlotTime']
        : null;

    final String displayDate = slotValue != null
        ? formatDate(slotValue)
        : (widget.selectedDate != null
              ? DateFormat('MMM - dd').format(widget.selectedDate!)
              : '-');


    // Calculate filtered count
    final filteredCount = _getFilteredCount();
    final totalCount = _getTotalCount();
    final isFiltered = _isFilterActive;

    return SlideTransition(
      position: _slideAnimation,
      child: FadeTransition(
        opacity: _fadeAnimation,
        child: Container(
          margin: const EdgeInsets.all(16), // Match the margin from reference
          padding: const EdgeInsets.symmetric(vertical: 12,horizontal: 12), // Match the padding from reference
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [Colors.deepPurple.shade500, Colors.deepPurple.shade600],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.deepPurple.withOpacity(0.15),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
                  // SizedBox(width: 1),

              // LEFT: Month - Day (e.g., Dec-18)
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      displayDate,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 18, // Increased font size
                        fontWeight: FontWeight.w900, // Made bolder
                        color: Colors.white,
                      ),
                    ),
                    if (isFiltered && totalCount > 0)
                      Padding(
                        padding: const EdgeInsets.only(
                          top: 4,
                        ), // Slightly more padding
                        child: Text(
                          '$filteredCount of $totalCount consultants',
                          style: TextStyle(
                            fontSize: 11, // Slightly larger
                            color: Colors.white.withOpacity(0.9),
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              // RIGHT: Location selector with filter indicator
              GestureDetector(
                onTap: widget.onFilterApplied,
                child: Container(
                  constraints: BoxConstraints(
                    maxWidth: MediaQuery.of(context).size.width * 0.35,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Filter indicator if any filter is active
                      if (isFiltered)
                        Container(
                          margin: const EdgeInsets.only(right: 4),
                          padding: const EdgeInsets.all(2),
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.orange,
                          ),
                          child: const Icon(
                            Icons.filter_alt,
                            size: 10,
                            color: Colors.white,
                          ),
                        ),

                      
                      Flexible(
                        child: Text(
                          widget.selectedBranchValue,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(width: 2),
                      const Icon(
                        Icons.arrow_drop_down,
                        size: 16,
                        color: Colors.white,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
