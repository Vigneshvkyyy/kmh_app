// ignore_for_file: public_member_api_docs, sort_constructors_first
// ignore_for_file: use_build_context_synchronously

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:kmh_my_app/core/constants/app_constants.dart';
import 'package:kmh_my_app/core/widgets/animated_dropdown_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../widgets/doctor_detail_widget.dart';

class CancelOpDetailPage extends StatefulWidget {
  final String logId;
  final Map<String, dynamic> consultant;
  final String location;
  final DateTime selectedDate;

  const CancelOpDetailPage({
    super.key,
    required this.logId,
    required this.consultant,
    required this.location,
    required this.selectedDate,
  });

  @override
  State<CancelOpDetailPage> createState() => _CancelOpDetailPageState();
}

class _CancelOpDetailPageState extends State<CancelOpDetailPage> {
  List<String> dropdownDuration = [
    "Duration",
    "1 hour",
    "2 hour",
    "3 hour",
    "4 hour",
  ];
  List<String> dropDownItemReason = [
    "Select",
    "Procedure/surgery",
    "Meeting",
    "Class/training",
    "Others",
  ];
  List<String> dropDownItemStatus = ["Select", "Revoke"];
  String selectedValue = 'Select';
  String selectedReasonValue = 'Select';
  String selectedDurationValue = 'Duration';
  String customReason = '';

  int? currentlyExpandedDropdownIndex;

  String slotDate = '';
  String slotTime = '';

  int? _selectedHour;
  int? _selectedMinute;
  String? _selectedAmPm;

  final List<int> hours = List.generate(12, (index) => (index + 1));
  final List<int> minutes = List.generate(12, (index) => index * 5);
  final List<String> amPms = ['AM', 'PM'];

  final _formKey = GlobalKey<FormState>();

  String? statusError;
  String? reasonError;
  String? customReasonError;
  String? timeErrorText;
  String? durationErrorText;

  final Map<String, String> branchLocationMap = {
    "Pallikaranai": "300300",
    "Adyar": "200300",
    "Medavakkam": "500500",
    "Siruseri": "900900",
  };

  DateTime parseCustomTime(String input) {
    try {
      final match = RegExp(
        r'(\d+):(\d+)(AM|PM)',
        caseSensitive: false,
      ).firstMatch(input);
      if (match != null) {
        int hour = int.parse(match.group(1)!);
        int minute = int.parse(match.group(2)!);
        String period = match.group(3)!.toUpperCase();

        if (period == 'PM' && hour < 12) hour += 12;
        if (period == 'AM' && hour == 12) hour = 0;

        return DateTime(2000, 1, 1, hour, minute);
      }
    } catch (e) {
      print('Time parsing failed: $e');
    }
    return DateTime(2000);
  }

  String get displayTime {
    if (_selectedHour != null &&
        _selectedMinute != null &&
        _selectedAmPm != null) {
      String min = _selectedMinute.toString().padLeft(2, '0');
      String hour = _selectedHour.toString().padLeft(2, "0");
      return '$hour:$min ${_selectedAmPm!}';
    }
    return 'Select Time';
  }

  Future<void> _postData() async {
    final prefs = await SharedPreferences.getInstance();
    final storedData = prefs.getString('loginData');
    final storeId = prefs.getString('firstId');

    String userAuthToken = '';
    if (storedData != null) {
      final Map<String, dynamic> loginMap = jsonDecode(storedData);
      final token = loginMap['UserAuthToken'];
      userAuthToken = token.toString();
    }

    // Use the selected date from widget instead of current date
    final visitStatusMap = {
      "Deferred": "4",
      "Leave": "5",
      "Cancel OP": "-1",
      "Revoke": "-9",
    };
    final statusCode = visitStatusMap[selectedValue] ?? "4";

    int hour = (_selectedHour ?? 8) % 12;
    if (_selectedAmPm == "PM") hour += 12;
    int minute = _selectedMinute ?? 0;

    // Use the selected date from widget instead of current date
    DateTime startTime = DateTime(
      widget.selectedDate.year,
      widget.selectedDate.month,
      widget.selectedDate.day,
      hour,
      minute,
    );

    int durationHours = int.tryParse(selectedDurationValue.split(' ')[0]) ?? 1;
    DateTime endTime = startTime.add(Duration(hours: durationHours));

    final locationId = branchLocationMap[widget.location.trim()] ?? "300300";

    final queryParams = {
      "VisitId": widget.consultant["VisitId"].toString(),
      "ScheduleId": widget.consultant["ScheduleId"].toString(),
      "VisitDate": startTime.toIso8601String(),
      "VisitEndDate": endTime.toIso8601String(),
      "VisitStatus": statusCode,
      "VisitRemarks": selectedReasonValue == "Others"
          ? customReason
          : selectedReasonValue,
      "visitReason": selectedReasonValue == "Others"
          ? customReason
          : selectedReasonValue,
      "LoginId": storeId,
      'locationid': locationId,
    };
    print(queryParams);
    final apiUrl = Uri(
      scheme: "http",
      host: "111.93.118.27",
      port: 80,
      path: "KmhInternalsApi/skyranger/v1/consultant/op/changes",
      queryParameters: queryParams,
    );

    final appAuthToken = AppConstants.appAuthToken;

    HttpClient client = HttpClient();
    HttpClientRequest request = await client.openUrl('POST', apiUrl);
    request.headers.contentType = ContentType.json;
    request.headers.add('Accept', 'application/json');
    request.headers.add('AppAuthToken', appAuthToken, preserveHeaderCase: true);
    request.headers.add('AuthToken', userAuthToken, preserveHeaderCase: true);
    request.headers.add(
      'registeredBy',
      storeId.toString(),
      preserveHeaderCase: true,
    );

    HttpClientResponse response = await request.close();
    final responseBody = await response.transform(utf8.decoder).join();
    final decode = jsonDecode(responseBody);
    _handleResponse(decode);
    // print("🔄 Sending update to API with Location ID: $locationId");
  }

  void _handleResponse(Map<String, dynamic> decode) {
    if (["Deferred", "Leave", "Cancel OP", "Revoke"].contains(selectedValue)) {
      // print("[[[[[[[[[[[[[[[[[[[[[[${decode["Text"]}");
      if (context.mounted) {
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text("Success"),
            content: Text(decode["Text"]),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.of(ctx).pop();
                  Navigator.of(context).pop(true);
                },
                child: const Text("OK"),
              ),
            ],
          ),
        );
      }
    }
  }

  @override
  void initState() {
    super.initState();
    final opSlotTime = widget.consultant['OPSlotTime'] ?? '';
    final parts = opSlotTime.trim().split(RegExp(r'\s+'));
    slotDate = parts.isNotEmpty ? parts[0] : '--';
    slotTime = parts.length >= 2 ? parts.sublist(1).join(' ') : '--';
  }

  @override
  Widget build(BuildContext context) {
    final consultant = widget.consultant;
    var size = MediaQuery.of(context).size;

    return Scaffold(
      appBar: AppBar(
        surfaceTintColor: Colors.white,
        backgroundColor: Colors.white,
        title: Text('Edit Schedule'),
        centerTitle: true,
      ),
      backgroundColor: Colors.white,
      bottomNavigationBar: Padding(
        padding: const EdgeInsets.fromLTRB(1, 1, 1, 1),
        child: editDropdownButton(context),
      ),
      body: Form(
        key: _formKey,
        child: consultant.isEmpty
            ? Center(child: CircularProgressIndicator())
            : SingleChildScrollView(
                padding: EdgeInsets.all(16),
                child: Column(
                  children: [
                    SizedBox(
                      child: DoctorDetailsWidget(
                        consultant: consultant,
                        slotDate: slotDate,
                        slotTime: slotTime,
                        location: widget.location,
                        editedBy: widget.logId,
                      ),
                    ),

                    SizedBox(height: size.height * 0.02),
                    AnimatedFancyDropdown(
                      selectedValue: selectedValue,
                      items: dropDownItemStatus,
                      isExpanded: currentlyExpandedDropdownIndex == 0,
                      onExpand: () {
                        setState(() {
                          currentlyExpandedDropdownIndex =
                              currentlyExpandedDropdownIndex == 0 ? null : 0;
                        });
                      },
                      onChanged: (val) {
                        setState(() {
                          selectedValue = val;
                          if (statusError != null) statusError = null;
                          currentlyExpandedDropdownIndex = null;
                        });
                      },
                    ),

                    if (statusError != null)
                      Padding(
                        padding: const EdgeInsets.only(left: 8, top: 4),
                        child: Text(
                          statusError!,
                          style: TextStyle(color: Colors.red),
                        ),
                      ),

                    // Show time selection only for certain statuses
                    if (selectedValue != "Select" && selectedValue != "Revoke")
                      Column(
                        children: [
                          SizedBox(height: size.height * 0.02),
                          _buildTimeSelection(),
                          if (timeErrorText != null)
                            Padding(
                              padding: const EdgeInsets.only(left: 8, top: 4),
                              child: Text(
                                timeErrorText!,
                                style: TextStyle(color: Colors.red),
                              ),
                            ),

                          SizedBox(height: size.height * 0.02),
                          AnimatedFancyDropdown(
                            selectedValue: selectedDurationValue,
                            items: dropdownDuration,
                            isExpanded: currentlyExpandedDropdownIndex == 1,
                            onExpand: () {
                              setState(() {
                                currentlyExpandedDropdownIndex =
                                    currentlyExpandedDropdownIndex == 1
                                    ? null
                                    : 1;
                              });
                            },
                            onChanged: (val) {
                              setState(() {
                                selectedDurationValue = val;
                                if (durationErrorText != null) {
                                  durationErrorText = null;
                                }
                                currentlyExpandedDropdownIndex = null;
                              });
                            },
                          ),
                          if (durationErrorText != null)
                            Padding(
                              padding: const EdgeInsets.only(left: 8, top: 4),
                              child: Text(
                                durationErrorText!,
                                style: TextStyle(color: Colors.red),
                              ),
                            ),

                          SizedBox(height: size.height * 0.02),
                          AnimatedFancyDropdown(
                            selectedValue: selectedReasonValue,
                            items: dropDownItemReason,
                            isExpanded: currentlyExpandedDropdownIndex == 2,
                            onExpand: () {
                              setState(() {
                                currentlyExpandedDropdownIndex =
                                    currentlyExpandedDropdownIndex == 2
                                    ? null
                                    : 2;
                              });
                            },
                            onChanged: (val) {
                              setState(() {
                                selectedReasonValue = val;
                                if (reasonError != null) reasonError = null;
                                currentlyExpandedDropdownIndex = null;
                              });
                            },
                          ),
                          if (reasonError != null)
                            Padding(
                              padding: const EdgeInsets.only(left: 8, top: 4),
                              child: Text(
                                reasonError!,
                                style: TextStyle(color: Colors.red),
                              ),
                            ),

                          // Show custom reason input only when "Others" is selected
                          if (selectedReasonValue == "Others")
                            Padding(
                              padding: const EdgeInsets.only(top: 16),
                              child: TextFormField(
                                decoration: InputDecoration(
                                  labelText: "Please specify reason",
                                  border: OutlineInputBorder(),
                                  errorText: customReasonError,
                                ),
                                onChanged: (value) {
                                  setState(() {
                                    customReason = value;
                                    if (customReasonError != null) {
                                      customReasonError = null;
                                    }
                                  });
                                },
                              ),
                            ),
                        ],
                      ),
                    SizedBox(height: size.height * 0.02),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildTimeSelection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          "Select Time",
          style: TextStyle(fontWeight: FontWeight.w500, fontSize: 16),
        ),
        SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            border: Border.all(color: Colors.grey.shade300),
            borderRadius: BorderRadius.circular(8),
          ),
          padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              // Hour dropdown
              Expanded(
                child: DropdownButtonFormField<int>(
                  initialValue: _selectedHour,
                  isExpanded: true,
                  decoration: InputDecoration.collapsed(hintText: null),
                  items: hours.map((hour) {
                    return DropdownMenuItem<int>(
                      value: hour,
                      child: Text(hour.toString()),
                    );
                  }).toList(),
                  onChanged: (value) {
                    setState(() {
                      _selectedHour = value;
                      if (timeErrorText != null) timeErrorText = null;
                    });
                  },
                  hint: Text("Hour"),
                ),
              ),

              Text(":", style: TextStyle(fontSize: 18)),

              // Minute dropdown
              Expanded(
                child: DropdownButtonFormField<int>(
                  initialValue: _selectedMinute,
                  isExpanded: true,
                  decoration: InputDecoration.collapsed(hintText: null),
                  items: minutes.map((minute) {
                    return DropdownMenuItem<int>(
                      value: minute,
                      child: Text(minute.toString().padLeft(2, '0')),
                    );
                  }).toList(),
                  onChanged: (value) {
                    setState(() {
                      _selectedMinute = value;
                      if (timeErrorText != null) timeErrorText = null;
                    });
                  },
                  hint: Text("Min"),
                ),
              ),

              // AM/PM dropdown
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _selectedAmPm,
                  isExpanded: true,
                  decoration: InputDecoration.collapsed(hintText: null),
                  items: amPms.map((ampm) {
                    return DropdownMenuItem<String>(
                      value: ampm,
                      child: Text(ampm),
                    );
                  }).toList(),
                  onChanged: (value) {
                    setState(() {
                      _selectedAmPm = value;
                      if (timeErrorText != null) timeErrorText = null;
                    });
                  },
                  hint: Text("AM/PM"),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Container editDropdownButton(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom > 0
            ? 0 // No extra padding when keyboard is visible
            : MediaQuery.of(
                context,
              ).padding.bottom, // Add padding for navigation bar
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            Expanded(
              child: ElevatedButton(
                onPressed: () {
                  bool isValid = true;
                  setState(() {
                    statusError = reasonError = customReasonError =
                        timeErrorText = durationErrorText = null;

                    if (selectedValue == 'Select') {
                      statusError = 'Please select a Status';
                      isValid = false;
                    }

                    // Additional validation for non-revoke actions
                    if (selectedValue != "Select" &&
                        selectedValue != "Revoke") {
                      if (_selectedHour == null ||
                          _selectedMinute == null ||
                          _selectedAmPm == null) {
                        timeErrorText = 'Please select a time';
                        isValid = false;
                      }

                      if (selectedDurationValue == 'Duration') {
                        durationErrorText = 'Please select duration';
                        isValid = false;
                      }

                      if (selectedReasonValue == 'Select') {
                        reasonError = 'Please select a reason';
                        isValid = false;
                      }

                      if (selectedReasonValue == 'Others' &&
                          customReason.isEmpty) {
                        customReasonError = 'Please specify the reason';
                        isValid = false;
                      }
                    }
                  });

                  if (isValid) _postData();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.deepPurple,
                  foregroundColor: Colors.white,
                  padding: EdgeInsets.symmetric(vertical: 14),
                ),
                child: Text("Update"),
              ),
            ),
            SizedBox(width: 16),
            Expanded(
              child: ElevatedButton(
                onPressed: () => Navigator.pop(context),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.deepPurple,
                  foregroundColor: Colors.white,
                  padding: EdgeInsets.symmetric(vertical: 14),
                ),
                child: Text("Cancel"),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
