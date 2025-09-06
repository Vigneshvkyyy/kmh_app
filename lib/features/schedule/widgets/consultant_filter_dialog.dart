import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/widgets/animated_dropdown_location.dart';

enum FilterType { all, leave, cancelOp, deferred, direct, videoCall }

class FilterDialog extends StatefulWidget {
final String initialBranchValue;
  final Set<FilterType> initialStatusFilters;
  final FilterType initialModeFilter;
  final DateTime? initialSelectedDate;
  final List<String> dropdownBranch;
  final Function(String, Set<FilterType>, FilterType, DateTime?) onApply;
  final Map<FilterType, int> statusCounts;
  final Map<FilterType, int> modeCounts; // ✅ Add this line

  const FilterDialog({
    super.key,
    required this.initialBranchValue,
    required this.initialStatusFilters,
    required this.initialModeFilter,
    required this.initialSelectedDate,
    required this.dropdownBranch,
    required this.onApply,
    required this.statusCounts,
    required this.modeCounts, // ✅ Add this line
  });

  @override
  State<FilterDialog> createState() => _FilterDialogState();
}

class _FilterDialogState extends State<FilterDialog>
    with SingleTickerProviderStateMixin {
  late String _tempBranchValue;
  late Set<FilterType> _tempStatusFilters;
  late FilterType _tempModeFilter;
  late DateTime? _tempSelectedDate;
  String? _branchErrorText;

  late AnimationController _controller;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _tempBranchValue = widget.initialBranchValue;
    _tempStatusFilters = {...widget.initialStatusFilters};
    _tempModeFilter = widget.initialModeFilter;
    _tempSelectedDate = widget.initialSelectedDate;

    _controller = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 300));
    _scaleAnimation =
        CurvedAnimation(parent: _controller, curve: Curves.easeOutBack);
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String _formatDate(DateTime date) {
    return DateFormat('dd-MM-yyyy').format(date);
  }

  @override
  Widget build(BuildContext context) {
    return ScaleTransition(
      scale: _scaleAnimation,
      child: Dialog(
        insetPadding: const EdgeInsets.all(16),
        backgroundColor: Colors.white.withOpacity(0.95),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
        ),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(22),
            boxShadow: [
              BoxShadow(
                color: Colors.deepPurple.withOpacity(0.15),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Center(
                child: Text(
                  "Consultants Filter",
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: Colors.deepPurple,
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // Branch + Date
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: AnimatedFancyDropdown2(
                      selectedValue: _tempBranchValue,
                      items: widget.dropdownBranch,
                      isExpanded: false,
                      onExpand: () {},
                      onChanged: (val) {
                        setState(() {
                          _tempBranchValue = val;
                          _branchErrorText = null;
                        });
                      },
                      errorText: _branchErrorText,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 3,
                    child: GestureDetector(
                      onTap: () async {
                        final now = DateTime.now();
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: _tempSelectedDate ?? now,
                          firstDate: now,
                          lastDate: DateTime(now.year, now.month + 3, now.day),
                          helpText: '',
                          initialEntryMode: DatePickerEntryMode.calendarOnly,
                          builder: (context, child) {
                            return Theme(
                              data: Theme.of(context).copyWith(
                                dialogBackgroundColor: Colors.white,
                                colorScheme: const ColorScheme.light(
                                  primary: Colors.deepPurple,
                                  onPrimary: Colors.white,
                                  surface: Colors.white,
                                  onSurface: Colors.black,
                                ),
                              ),
                              child: child!,
                            );
                          },
                        );
                        if (picked != null && picked != _tempSelectedDate) {
                          setState(() => _tempSelectedDate = picked);
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 14),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: Colors.grey.shade300),
                          boxShadow: _tempSelectedDate != null
                              ? [
                                  BoxShadow(
                                    color: Colors.deepPurple.withOpacity(0.12),
                                    blurRadius: 10,
                                    offset: const Offset(0, 3),
                                  )
                                ]
                              : [],
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                _tempSelectedDate != null
                                    ? _formatDate(_tempSelectedDate!)
                                    : "Select Date",
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: _tempSelectedDate == null
                                      ? Colors.grey
                                      : Colors.black,
                                ),
                              ),
                            ),
                            Icon(Icons.calendar_today,
                                size: 17, color: Colors.grey.shade600),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 20),

              // Status Filter
              const Text("Status",
                  style:
                      TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _buildHorizontalChipOption(
                        context, value: FilterType.all, label: 'All'),
                    _buildHorizontalChipOption(
                        context, value: FilterType.leave, label: 'Leave'),
                    _buildHorizontalChipOption(
                        context, value: FilterType.cancelOp, label: 'Cancelled'),
                    _buildHorizontalChipOption(
                        context, value: FilterType.deferred, label: 'Deferred'),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // Mode Filter
              const Text("Consultation Mode",
                  style:
                      TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _buildHorizontalRadioOption(context,
                        value: FilterType.all,
                        groupValue: _tempModeFilter,
                        label: 'All',
                        onChanged: (val) =>
                            setState(() => _tempModeFilter = val!)),
                    _buildHorizontalRadioOption(context,
                        value: FilterType.direct,
                        groupValue: _tempModeFilter,
                        label: 'Direct',
                        onChanged: (val) =>
                            setState(() => _tempModeFilter = val!)),
                    _buildHorizontalRadioOption(context,
                        value: FilterType.videoCall,
                        groupValue: _tempModeFilter,
                        label: 'Video',
                        onChanged: (val) =>
                            setState(() => _tempModeFilter = val!)),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // Buttons
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.deepPurple,
                        side: BorderSide(color: Colors.deepPurple.shade200),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      child: const Text('Close',
                          style: TextStyle(fontWeight: FontWeight.w600)),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {
                        widget.onApply(
                          _tempBranchValue,
                          _tempStatusFilters,
                          _tempModeFilter,
                          _tempSelectedDate,
                        );
                        Navigator.of(context).pop();
                      },
                      style: ElevatedButton.styleFrom(
                        padding: EdgeInsets.zero,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                        elevation: 6,
                        shadowColor: Colors.deepPurple.withOpacity(0.4),
                      ),
                      child: Ink(
                        decoration: BoxDecoration(
                          color: Colors.deepPurple,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Container(
                          alignment: Alignment.center,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: const Text(
                            'Apply',
                            style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Colors.white),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Multi-select chips for Status
  Widget _buildHorizontalChipOption(
    BuildContext context, {
    required FilterType value,
    required String label,
  }) {
    final isSelected = _tempStatusFilters.contains(value);

    // ✅ Only show counts for statuses other than "All"
    final shouldShowCount = value != FilterType.all;
    final count = widget.statusCounts[value] ?? 0;
    final displayLabel =
        (shouldShowCount && count > 0) ? "$label ($count)" : label;

    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        showCheckmark: false,
        label: Text(
          displayLabel,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w900,
            color: isSelected ? Colors.deepPurple : Colors.grey.shade700,
          ),
        ),
        selected: isSelected,
        onSelected: (selected) {
          setState(() {
            if (value == FilterType.all) {
              if (selected) {
                _tempStatusFilters
                  ..clear()
                  ..add(FilterType.all);
              } else {
                _tempStatusFilters.remove(FilterType.all);
              }
            } else {
              if (selected) {
                _tempStatusFilters.add(value);
                _tempStatusFilters.remove(FilterType.all);
              } else {
                _tempStatusFilters.remove(value);
                if (_tempStatusFilters.isEmpty) {
                  _tempStatusFilters.add(FilterType.all);
                }
              }
            }
          });
        },
        selectedColor: Colors.deepPurple.withOpacity(0.1),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(
            color: isSelected ? Colors.deepPurple : Colors.grey.shade300,
            width: 1.2,
          ),
        ),
        backgroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
      ),
    );
  }

  /// Single-select chips for Mode
/// Single-select chips for Mode
Widget _buildHorizontalRadioOption(
  BuildContext context, {
  required FilterType value,
  required FilterType groupValue,
  required String label,
  required ValueChanged<FilterType?> onChanged,
}) {
  final isSelected = value == groupValue;
  
  // ✅ Get count for this mode (excluding "All")
  final shouldShowCount = value != FilterType.all;
  final count = widget.modeCounts[value] ?? 0;
  final displayLabel = 
      (shouldShowCount && count > 0) ? "$label ($count)" : label;

  return Padding(
    padding: const EdgeInsets.only(right: 8),
    child: ChoiceChip(
      showCheckmark: false,
      label: Text(
        displayLabel, // ✅ Use displayLabel with count
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: isSelected ? Colors.deepPurple : Colors.grey.shade700,
        ),
      ),
      selected: isSelected,
      onSelected: (selected) => onChanged(selected ? value : null),
      selectedColor: Colors.deepPurple.withOpacity(0.1),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: isSelected ? Colors.deepPurple : Colors.grey.shade300,
          width: 1.2,
        ),
      ),
      backgroundColor: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
    ),
  );
}
}
