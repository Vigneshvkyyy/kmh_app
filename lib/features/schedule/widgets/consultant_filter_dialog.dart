import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/widgets/animated_dropdown_location.dart';

enum FilterType { all, leave, cancelOp, deferred, direct, videoCall }

class FilterDialog extends StatefulWidget {
  final String initialBranchValue;
  final FilterType initialStatusFilter;
  final FilterType initialModeFilter;
  final DateTime? initialSelectedDate;
  final List<String> dropdownBranch;
  final Function(String, FilterType, FilterType, DateTime?) onApply;

  const FilterDialog({
    super.key,
    required this.initialBranchValue,
    required this.initialStatusFilter,
    required this.initialModeFilter,
    required this.initialSelectedDate,
    required this.dropdownBranch,
    required this.onApply,
  });

  @override
  State<FilterDialog> createState() => _FilterDialogState();
}

class _FilterDialogState extends State<FilterDialog> {
  late String _tempBranchValue;
  late FilterType _tempStatusFilter;
  late FilterType _tempModeFilter;
  late DateTime? _tempSelectedDate;
  String? _branchErrorText;

  @override
  void initState() {
    super.initState();
    _tempBranchValue = widget.initialBranchValue;
    _tempStatusFilter = widget.initialStatusFilter;
    _tempModeFilter = widget.initialModeFilter;
    _tempSelectedDate = widget.initialSelectedDate;
  }

  String _formatDate(DateTime date) {
    return DateFormat('dd-MM-yyyy').format(date);
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.08),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Title
            Center(
              child: AnimatedOpacity(
                opacity: 1,
                duration: const Duration(milliseconds: 600),
                child: const Text(
                  "Consultants Filter",
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.deepPurple,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),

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
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      curve: Curves.easeInOut,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.grey.shade400),
                        boxShadow: _tempSelectedDate != null
                            ? [
                                BoxShadow(
                                  color: Colors.deepPurple.withOpacity(0.15),
                                  blurRadius: 8,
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
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: _tempSelectedDate == null ? Colors.grey : Colors.black,
                              ),
                            ),
                          ),
                          Icon(Icons.calendar_today, size: 16, color: Colors.grey.shade600),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),

            // Status Filter
            const Text("Status", style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _buildHorizontalRadioOption(context, value: FilterType.all, groupValue: _tempStatusFilter, label: 'All',
                    onChanged: (val) => setState(() => _tempStatusFilter = val!)),
                  _buildHorizontalRadioOption(context, value: FilterType.leave, groupValue: _tempStatusFilter, label: 'Leave',
                    onChanged: (val) => setState(() => _tempStatusFilter = val!)),
                  _buildHorizontalRadioOption(context, value: FilterType.cancelOp, groupValue: _tempStatusFilter, label: 'Cancelled',
                    onChanged: (val) => setState(() => _tempStatusFilter = val!)),
                  _buildHorizontalRadioOption(context, value: FilterType.deferred, groupValue: _tempStatusFilter, label: 'Deferred',
                    onChanged: (val) => setState(() => _tempStatusFilter = val!)),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Mode Filter
            const Text("Consultation Mode", style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _buildHorizontalRadioOption(context, value: FilterType.all, groupValue: _tempModeFilter, label: 'All',
                    onChanged: (val) => setState(() => _tempModeFilter = val!)),
                  _buildHorizontalRadioOption(context, value: FilterType.direct, groupValue: _tempModeFilter, label: 'Direct',
                    onChanged: (val) => setState(() => _tempModeFilter = val!)),
                  _buildHorizontalRadioOption(context, value: FilterType.videoCall, groupValue: _tempModeFilter, label: 'Video',
                    onChanged: (val) => setState(() => _tempModeFilter = val!)),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // Buttons
            Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.grey.shade300,
                      foregroundColor: Colors.black87,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    child: const Text('Close'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () {
                      widget.onApply(_tempBranchValue, _tempStatusFilter, _tempModeFilter, _tempSelectedDate);
                      Navigator.of(context).pop();
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.deepPurple,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      elevation: 4,
                      shadowColor: Colors.deepPurple.withOpacity(0.4),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    child: const Text('Apply', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHorizontalRadioOption(
    BuildContext context, {
    required FilterType value,
    required FilterType groupValue,
    required String label,
    required ValueChanged<FilterType?> onChanged,
  }) {
    final isSelected = value == groupValue;

    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ChoiceChip(
        showCheckmark: false,
        avatar: null,
        label: Text(label, style: const TextStyle(fontSize: 11.5, color: Colors.black, fontWeight: FontWeight.bold)),
        selected: isSelected,
        onSelected: (selected) => onChanged(selected ? value : null),
        selectedColor: Colors.white,
        labelStyle: TextStyle(
          color: isSelected ? Colors.deepPurple : Colors.grey.shade800,
          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: isSelected ? Colors.deepPurple : Colors.grey.shade300,
            width: 1,
          ),
        ),
        backgroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 6),
      ),
    );
  }
}