import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kmh_my_app/core/constants/app_constants.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:connectivity_plus/connectivity_plus.dart';

import '../../../core/widgets/animated_dropdown_widget.dart';
import '../widgets/doctor_detail_widget.dart';
import '../widgets/op_duration_widget.dart';

class EditPage extends StatefulWidget {
  final String logId;
  final Map<String, dynamic> consultant;
  final String location;
  final DateTime selectedDate;

  EditPage({
    Key? key,
    required this.logId,
    required this.consultant,
    required this.location,
    required this.selectedDate,
  }) : super(key: key);

  @override
  State<EditPage> createState() => _EditPageState();
}

class _EditPageState extends State<EditPage> {
  List<String> dropdownDuration = [
    "Select OPDuration",
    "1 hour",
    "2 hour",
    "3 hour",
    "4 hour",
  ];
  List<String> dropDownItemReason = [
    "Select Reason",
    "Branch visit",
    "Meeting",
    "Photo/video shoot",
    "Conference",
    "Procedure/surgery",
    "Class/training",
    "Personal reasons",
    "Sick leave",
    "Others",
  ];
  List<String> dropDownItemStatus = [
    "Select Status",
    "Deferred",
    "Leave",
    "Cancel OP",
  ];
  String selectedValue = 'Select Status';
  String selectedReasonValue = 'Select Reason';
  String selectedDurationValue = 'Select OPDuration';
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

  int? currentlyExpandedIndex;

  // -------------------- Connectivity Variables --------------------
  final Connectivity _connectivity = Connectivity();
  bool _isConnected = true;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;
  // ---------------------------------------------------------------

  @override
  void initState() {
    super.initState();
    final opSlotTime = widget.consultant['OPSlotTime'] ?? '';
    final parts = opSlotTime.trim().split(RegExp(r'\s+'));
    slotDate = parts.isNotEmpty ? parts[0] : '--';
    slotTime = parts.length >= 2 ? parts.sublist(1).join(' ') : '--';
    
    // Initialize connectivity check
    _initConnectivity();
    
    // Listen to connectivity changes
    _connectivitySubscription = _connectivity.onConnectivityChanged.listen(
      _updateConnectionStatus,
    );
  }

  @override
  void dispose() {
    _connectivitySubscription?.cancel();
    super.dispose();
  }

  // -------------------- Connectivity Methods --------------------
  Future<void> _initConnectivity() async {
    try {
      final List<ConnectivityResult> result = await _connectivity
          .checkConnectivity();
      await _updateConnectionStatus(result);
    } catch (e) {
      print("Couldn't check connectivity status: $e");
    }
  }

  Future<void> _updateConnectionStatus(List<ConnectivityResult> results) async {
  final isConnected =
      results.isNotEmpty &&
      results.any((result) => result != ConnectivityResult.none);

  if (!mounted) return; // 🔥 prevent setState after dispose

  setState(() {
    _isConnected = isConnected;
  });

  // Optional: show snackbar only when widget is alive
  // if (!isConnected && mounted) {
  //   ScaffoldMessenger.of(context).showSnackBar(
  //     SnackBar(content: Text('No internet connection')),
  //   );
  // }
}

  // ---------------------------------------------------------------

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
    return 'Select OPTime';
  }

  void _showTimePickerDialog() {
    String opSlot = widget.consultant['OPSlotTime'] ?? '';
    String timeRange = opSlot.split(' ').skip(1).join(' ').trim();
    String startTimeStr = timeRange.split('-').first.trim();

    final startTime = parseCustomTime(startTimeStr);
    int tempHour =
        _selectedHour ?? (startTime.hour % 12 == 0 ? 12 : startTime.hour % 12);
    int tempMinute = _selectedMinute ?? startTime.minute;
    String tempAmPm = _selectedAmPm ?? (startTime.hour >= 12 ? "PM" : "AM");

    showGeneralDialog(
      context: context,
      barrierDismissible: true, // Allow tapping outside to dismiss
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      barrierColor: Colors.black.withOpacity(0.4),
      transitionDuration: Duration(milliseconds: 400),
      pageBuilder: (context, animation, secondaryAnimation) {
        return Center(
          child: GestureDetector(
            onTap: () =>
                Navigator.pop(context), // Close dialog when tapping outside
            behavior: HitTestBehavior.opaque, // Ensure entire area is tappable
            child: Material(
              color: Colors.transparent,
              child: SlideTransition(
                position: Tween<Offset>(begin: Offset(0, 0.2), end: Offset.zero)
                    .animate(
                      CurvedAnimation(
                        parent: animation,
                        curve: Curves.easeOutCubic,
                      ),
                    ),
                child: ScaleTransition(
                  scale: CurvedAnimation(
                    parent: animation,
                    curve: Curves.easeOutBack,
                  ),
                  child: FadeTransition(
                    opacity: CurvedAnimation(
                      parent: animation,
                      curve: Curves.easeInOut,
                    ),
                    child: AlertDialog(
                      backgroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      title: Text(
                        'Select OP Slot Time',
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.black,
                        ),
                      ),
                      content: StatefulBuilder(
                        builder: (context, setDialogState) {
                          return SingleChildScrollView(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Row(
                                  children: [
                                    // Hour Dropdown
                                    Expanded(
                                      child: Container(
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                          border: Border.all(
                                            color: Colors.grey.shade300,
                                          ),
                                        ),
                                        padding: EdgeInsets.symmetric(
                                          horizontal: 8,
                                        ),
                                        child: DropdownButtonHideUnderline(
                                          child: DropdownButton<int>(
                                            isExpanded: true,
                                            value: tempHour,
                                            style: TextStyle(
                                              color: Colors.black,
                                            ),
                                            dropdownColor: Colors.white,
                                            items: hours.map((h) {
                                              return DropdownMenuItem(
                                                value: h,
                                                child: Text(h.toString()),
                                              );
                                            }).toList(),
                                            onChanged: (value) =>
                                                setDialogState(
                                                  () => tempHour = value!,
                                                ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    SizedBox(width: 8),

                                    // Minute Dropdown
                                    Expanded(
                                      child: Container(
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                          border: Border.all(
                                            color: Colors.grey.shade300,
                                          ),
                                        ),
                                        padding: EdgeInsets.symmetric(
                                          horizontal: 8,
                                        ),
                                        child: DropdownButtonHideUnderline(
                                          child: DropdownButton<int>(
                                            isExpanded: true,
                                            value: tempMinute,
                                            style: TextStyle(
                                              color: Colors.black,
                                            ),
                                            dropdownColor: Colors.white,
                                            items: minutes.map((m) {
                                              return DropdownMenuItem(
                                                value: m,
                                                child: Text(
                                                  m.toString().padLeft(2, '0'),
                                                ),
                                              );
                                            }).toList(),
                                            onChanged: (value) =>
                                                setDialogState(
                                                  () => tempMinute = value!,
                                                ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    SizedBox(width: 8),

                                    // AM/PM Dropdown
                                    Expanded(
                                      child: Container(
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                          border: Border.all(
                                            color: Colors.grey.shade300,
                                          ),
                                        ),
                                        padding: EdgeInsets.symmetric(
                                          horizontal: 8,
                                        ),
                                        child: DropdownButtonHideUnderline(
                                          child: DropdownButton<String>(
                                            isExpanded: true,
                                            value: tempAmPm,
                                            style: TextStyle(
                                              color: Colors.black,
                                            ),
                                            dropdownColor: Colors.white,
                                            items: amPms.map((p) {
                                              return DropdownMenuItem(
                                                value: p,
                                                child: Text(p),
                                              );
                                            }).toList(),
                                            onChanged: (value) =>
                                                setDialogState(
                                                  () => tempAmPm = value!,
                                                ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: Text(
                            'Cancel',
                            style: TextStyle(
                              color: Colors.deepPurple,
                            ),
                          ),
                        ),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.deepPurple,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                         onPressed: () {
  if (mounted) {
    setState(() {
      _selectedHour = tempHour;
      _selectedMinute = tempMinute;
      _selectedAmPm = tempAmPm;
      timeErrorText = null;
    });
  }
  if (Navigator.canPop(context)) {
    Navigator.pop(context);
  }
},

                          child: Text(
                            'OK',
                            style: TextStyle(
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  // Fix the duration parsing issue here
  Duration _parseDuration(String durationString) {
    if (durationString.contains(":")) {
      // Handle format like "01:30 hr"
      List<String> parts = durationString.split(':');
      int hours = int.tryParse(parts[0]) ?? 0;
      int minutes = int.tryParse(parts[1].split(' ')[0]) ?? 0;
      return Duration(hours: hours, minutes: minutes);
    } else if (durationString.contains("Min")) {
      // Handle format like "45 Min"
      int minutes = int.tryParse(durationString.split(' ')[0]) ?? 0;
      return Duration(minutes: minutes);
    } else {
      // Handle format like "1 Hrs" or "2 hour"
      int hours = int.tryParse(durationString.split(' ')[0]) ?? 1;
      return Duration(hours: hours);
    }
  }

  Future<void> _postData(DateTime selectedDate) async {
    // Check internet connection before making API call
    if (!_isConnected) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('No internet connection. Please check your connection and try again.'),
            backgroundColor: Colors.grey,
          ),
        );
      }
      return;
    }

    final prefs = await SharedPreferences.getInstance();
    final storedData = prefs.getString('loginData');
    final storeId = prefs.getString('firstId');

    String userAuthToken = '';
    if (storedData != null) {
      final Map<String, dynamic> loginMap = jsonDecode(storedData);
      final token = loginMap['UserAuthToken'];
      userAuthToken = token.toString();
    }

    // 🔹 Map status to code
    final visitStatusMap = {"Deferred": "4", "Leave": "5", "Cancel OP": "-1"};
    final statusCode = visitStatusMap[selectedValue] ?? "4";

    // 🔹 Build startTime using selectedDate instead of DateTime.now()
    int hour = (_selectedHour ?? 8) % 12;
    if (_selectedAmPm == "PM") hour += 12;
    int minute = _selectedMinute ?? 0;

    DateTime startTime = DateTime(
      selectedDate.year,
      selectedDate.month,
      selectedDate.day,
      hour,
      minute,
    );

    // 🔹 Duration - Fixed parsing
    Duration duration = _parseDuration(selectedDurationValue);
    DateTime endTime = startTime.add(duration);

    // 🔹 Location
    final locationId = branchLocationMap[widget.location.trim()] ?? "300300";

    final queryParams = {
      "VisitId": (widget.consultant["VisitId"] ?? "").toString(),
      "ScheduleId": (widget.consultant["ScheduleId"] ?? "").toString(),
      "VisitDate": startTime.toIso8601String(),
      "VisitEndDate": endTime.toIso8601String(),
      "VisitStatus": statusCode,
      "VisitRemarks": customReason.trim().isEmpty
          ? selectedReasonValue
          : customReason.trim(),
      "visitReason": selectedReasonValue,
      "LoginId": storeId ?? "",
      "locationid": locationId,
    };

    final apiUrl = Uri(
      scheme: "http",
      host: "111.93.118.27",
      port: 80,
      path: "KmhIApi/skyranger/v1/consultant/op/changes",
      queryParameters: queryParams,
    );

    final appAuthToken =
       AppConstants.appAuthToken;

    try {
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

      print("📥 Response code: ${response.statusCode}");
      print("📥 Response body: $responseBody");
    } on SocketException catch (_) {
      // if (mounted) {
      //   ScaffoldMessenger.of(context).showSnackBar(
      //     SnackBar(
      //       content: Text('No internet connection. Please check your connection and try again.'),
      //       backgroundColor: Colors.grey,
      //     ),
      //   );
      // }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('An error occurred: ${e.toString()}'),
            backgroundColor: Colors.grey,
          ),
        );
      }
    }
  }

  //==========================================================================

  void _handleResponse(Map<String, dynamic> decode) {
    if (["Deferred", "Leave", "Cancel OP"].contains(selectedValue)) {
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
  Widget build(BuildContext context) {
    final consultant = widget.consultant;
    var size = MediaQuery.of(context).size;

    return Scaffold(
      resizeToAvoidBottomInset: true,
      appBar: AppBar(
        surfaceTintColor: Colors.white,   
        backgroundColor: Colors.grey.shade100,
        title: Text('Edit Schedule'),
        centerTitle: true,
      ),
      // Add connectivity status indicator to the UI
      body: Stack(
        children: [
          Form(
            key: _formKey,
            child: consultant.isEmpty
                ? Center(child: CircularProgressIndicator())
                : SingleChildScrollView(
                    padding: EdgeInsets.symmetric(horizontal: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Show connectivity status at the top
                        if (!_isConnected)
                          Container(
                            width: double.infinity,
                            padding: EdgeInsets.all(8),
                            color: Colors.grey,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.wifi_off, color: Colors.white, size: 16),
                                SizedBox(width: 8),
                                Text(
                                  'No internet connection',
                                  style: TextStyle(color: Colors.white),
                                ),
                              ],
                            ),
                          ),
                        
                        SizedBox(
                          child: DoctorDetailsWidget(
                            consultant: consultant,
                            slotDate: slotDate,
                            slotTime: slotTime,
                            location: widget.location,
                            editedBy: widget.logId
                          ),
                        ),

                        SizedBox(height: size.height * 0.02),
                        AnimatedFancyDropdown(
                          selectedValue: selectedValue,
                          items: dropDownItemStatus,
                          isExpanded: currentlyExpandedIndex == 0,
                          onExpand: () {
                            setState(() {
                              currentlyExpandedIndex = (currentlyExpandedIndex == 0)
                                  ? null
                                  : 0;
                            });
                          },
                          onChanged: (val) {
                            setState(() {
                              selectedValue = val;
                              statusError = null;
                              currentlyExpandedIndex = null;

                              if (val != "Deferred") {
                                // Reset deferred-specific fields
                                _selectedHour = null;
                                _selectedMinute = null;
                                _selectedAmPm = null;
                                selectedDurationValue = "Select OPDuration";
                                timeErrorText = null;
                                durationErrorText = null;
                              }
                            });
                          },
                        ),

                        if (statusError != null)
                          Padding(
                            padding: const EdgeInsets.only(left: 8, top: 4),
                            child: Text(
                              statusError!,
                              style: TextStyle(color: Colors.red, fontSize: 12),
                            ),
                          ),
                        SizedBox(height: size.height * 0.01),

                        if (selectedValue == "Deferred") ...[
                          SizedBox(height: size.height * 0.01),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.start,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(flex: 10, child: _buildOpTimeRow()),
                            ],
                          ),
                        ],

                        AnimatedFancyDropdown(
                          selectedValue: selectedReasonValue,
                          items: dropDownItemReason,
                          isExpanded: currentlyExpandedIndex == 1,
                          onExpand: () {
                            setState(() {
                              currentlyExpandedIndex = (currentlyExpandedIndex == 1)
                                  ? null
                                  : 1;
                            });
                          },
                          onChanged: (val) {
                            setState(() {
                              selectedReasonValue = val;
                              reasonError = null;
                              customReasonError = null; // <-- clear error
                              if (val != 'Others') {
                                customReason = ''; // optionally clear text
                              }
                              currentlyExpandedIndex = null;
                            });
                          },
                        ),

                        if (reasonError != null)
                          Padding(
                            padding: const EdgeInsets.only(left: 8, top: 4),
                            child: Text(
                              reasonError!,
                              style: TextStyle(color: Colors.red, fontSize: 12),
                            ),
                          ),
                        //=========================================REMARKS
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Container(
                            width: double.infinity,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(
                                16,
                              ), // smooth curve
                              boxShadow: const [
                                BoxShadow(
                                  color: Colors.black12,
                                  blurRadius: 12,
                                  offset: Offset(0, 6),
                                ),
                              ],
                              border: Border.all(color: Colors.grey.shade300),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(
                                16,
                              ), // clip child to curve
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  TextFormField(
                                    onChanged: (value) {
                                      setState(() {
                                        customReason = value;
                                        customReasonError = null;
                                      });
                                    },
                                    maxLines: 3,
                                    style: GoogleFonts.poppins(
                                      fontSize: 14,
                                      color: Colors.black,
                                    ),
                                    decoration: InputDecoration(
                                      hintText: selectedReasonValue == "Others"
                                          ? "Enter your remarks here..."
                                          : "Enter your remarks here... (optional)",
                                      hintStyle: TextStyle(
                                        fontSize: 12,
                                        color: Colors.grey,
                                      ), // Optional message
                                      filled: true,
                                      fillColor: Colors.white,
                                      contentPadding: const EdgeInsets.symmetric(
                                        horizontal: 18,
                                        vertical: 14,
                                      ),
                                      border: InputBorder.none,
                                    ),
                                  ),

                                  if (customReasonError != null)
                                    Padding(
                                      padding: const EdgeInsets.only(
                                        left: 16,
                                        bottom: 8,
                                      ),
                                      child: Text(
                                        customReasonError!,
                                        style: TextStyle(
                                          color: Colors.red,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        SizedBox(height: size.height * 0.01,)
                      ],
                    ),
                  ),
          ),
        ],
      ),
      bottomNavigationBar: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          bottom: MediaQuery.of(context).viewInsets.bottom + 5,
          top: 8,
        ),
        child: SafeArea(
          child: editDropdownButton(context),
        ),
      ),
    );
  }

  Row editDropdownButton(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: ElevatedButton(
            onPressed: () async {
              // First, validate the TextFormField (remarks)
              bool isFormValid = _formKey.currentState?.validate() ?? true;

              setState(() {
                // Reset all manual error messages
                statusError = reasonError = customReasonError = timeErrorText =
                    durationErrorText = null;

                // Validate Status dropdown
                if (selectedValue == 'Select Status') {
                  statusError = 'Please select a Status';
                  isFormValid = false;
                }

                // Validate Reason dropdown
                if (selectedReasonValue == 'Select Reason') {
                  reasonError = 'Please select a Reason';
                  isFormValid = false;
                }

                // Validate custom remarks if "Others" is selected
                if (selectedReasonValue == 'Others' &&
                    customReason.trim().isEmpty) {
                  customReasonError = 'Please enter reason';
                  isFormValid = false;
                }

                // Validate Deferred time & duration
                if (selectedValue == "Deferred") {
                  if (_selectedHour == null ||
                      _selectedMinute == null ||
                      _selectedAmPm == null) {
                    timeErrorText = 'Please select OP Time';
                    isFormValid = false;
                  }

                  if (selectedDurationValue == "Select OPDuration") {
                    durationErrorText = 'Please select OP Duration';
                    isFormValid = false;
                  }
                }
              });

              // If everything is valid, proceed to post data
              if (isFormValid) {
                await _postData(widget.selectedDate);
              }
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
    );
  }

  Widget _buildOpTimeRow() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GestureDetector(
          onTap: _showTimePickerDialog,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black12,
                  blurRadius: 12,
                  offset: Offset(0, 6),
                ),
              ],
              border: Border.all(color: Colors.grey.shade300),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    displayTime.toString(),
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w400,
                      color: Colors.black,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                 Icon(
                  Icons.access_time_filled_rounded,
                  color: Colors.grey.shade500,
                ),
              ],
            ),
          ),
        ),
        if (timeErrorText != null)
          Padding(
            padding: const EdgeInsets.only(left: 8, top: 4),
            child: Text(
              timeErrorText!,
              style: TextStyle(color: Colors.red, fontSize: 14),
            ),
          ),

        const SizedBox(height: 15),

        GridDropdownDuration(
          selectedValue: selectedDurationValue,
          onChanged: (val) {
            setState(() {
              selectedDurationValue = val;
              durationErrorText = null;
            });
          },
        ),
        const SizedBox(height: 15),

        if (durationErrorText != null)
          Padding(
            padding: const EdgeInsets.only(left: 8, top: 4),
            child: Text(
              durationErrorText!,
              style: TextStyle(color: Colors.red, fontSize: 14),
            ),
          ),
      ],
    );
  }
}