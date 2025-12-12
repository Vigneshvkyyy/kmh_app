import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kmh_my_app/core/constants/app_constants.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/widgets/animated_dropdown_widget.dart';
import '../widgets/doctor_detail_widget.dart';
import '../widgets/op_duration_widget.dart';

class EditPage extends StatefulWidget {
  final String logId;
  final Map<String, dynamic> consultant;
  final String location;
  final DateTime selectedDate;

  const EditPage({
    super.key,
    required this.logId,
    required this.consultant,
    required this.location,
    required this.selectedDate,
  });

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
    "Stop Booking",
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

  // Add controller for Stop Booking input field
  TextEditingController stopBookingController = TextEditingController();
  String? stopBookingError;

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

  // Loading state - Now using ValueNotifier for button-specific loading
  final ValueNotifier<bool> _isButtonLoading = ValueNotifier<bool>(false);
  final bool _isPageLoading = false;

  // Track if consultant time has ended
  bool _hasConsultantTimeEnded = false;

  @override
  void initState() {
    super.initState();
    final opSlotTime = widget.consultant['OPSlotTime'] ?? '';
    final parts = opSlotTime.trim().split(RegExp(r'\s+'));
    slotDate = parts.isNotEmpty ? parts[0] : '--';
    slotTime = parts.length >= 2 ? parts.sublist(1).join(' ') : '--';

    // Initialize with current consultant time for deferred status
    _initializeTimeFromConsultant();

    // Check if consultant time has ended (ONLY FOR TODAY)
    _checkIfConsultantTimeEnded();

    // Initialize connectivity check
    _initConnectivity();

    // Listen to connectivity changes
    _connectivitySubscription = _connectivity.onConnectivityChanged.listen(
      _updateConnectionStatus,
    );
  }

  void _initializeTimeFromConsultant() {
    try {
      final opSlot = widget.consultant['OPSlotTime'] ?? '';
      if (opSlot.isNotEmpty) {
        // Extract the time range part (e.g., "9:00 AM - 11:00 AM")
        final timeRange = opSlot.split(' ').skip(1).join(' ').trim();
        final times = timeRange.split('-');

        if (times.length >= 1) {
          final startTimeStr = times[0].trim();
          final startTime = parseCustomTime(startTimeStr);

          // Convert 24-hour format to 12-hour format for display
          int hour12 = startTime.hour % 12;
          if (hour12 == 0) hour12 = 12;

          setState(() {
            _selectedHour = hour12;
            _selectedMinute = startTime.minute;
            _selectedAmPm = startTime.hour >= 12 ? "PM" : "AM";
          });
        }
      }
    } catch (e) {
      debugPrint('Error initializing time from consultant: $e');
    }
  }

  void _checkIfConsultantTimeEnded() {
    try {
      // Get current date
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);

      // Get selected date (date of the schedule)
      final selectedDate = widget.selectedDate;
      final scheduleDate = DateTime(
        selectedDate.year,
        selectedDate.month,
        selectedDate.day,
      );

      // Check if the schedule is for TODAY
      final bool isToday = today.isAtSameMomentAs(scheduleDate);

      // If it's not today, don't check for end time
      if (!isToday) {
        setState(() {
          _hasConsultantTimeEnded = false;
        });
        return;
      }

      // Parse the end time from the consultant's slot time
      final opSlot = widget.consultant['OPSlotTime'] ?? '';
      if (opSlot.isNotEmpty) {
        // Extract the time range part (e.g., "9:00 AM - 11:00 AM")
        final timeRange = opSlot.split(' ').skip(1).join(' ').trim();
        final times = timeRange.split('-');

        if (times.length >= 2) {
          final endTimeStr = times[1].trim();
          final endTime = parseCustomTime(endTimeStr);

          // Create a DateTime for today with the end time
          final endTimeToday = DateTime(
            now.year,
            now.month,
            now.day,
            endTime.hour,
            endTime.minute,
          );

          // Check if current time is after the end time
          setState(() {
            _hasConsultantTimeEnded = now.isAfter(endTimeToday);
          });
        }
      }
    } catch (e) {
      debugPrint('Error checking consultant time: $e');
      setState(() {
        _hasConsultantTimeEnded = false;
      });
    }
  }

  @override
  void dispose() {
    _connectivitySubscription?.cancel();
    stopBookingController.dispose();
    _isButtonLoading.dispose(); // Dispose the ValueNotifier
    super.dispose();
  }

  // -------------------- Connectivity Methods --------------------
  Future<void> _initConnectivity() async {
    try {
      final List<ConnectivityResult> result = await _connectivity
          .checkConnectivity();
      await _updateConnectionStatus(result);
    } catch (e) {
      debugPrint("Couldn't check connectivity status: $e");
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
      debugPrint('Time parsing failed: $e');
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
    if (_hasConsultantTimeEnded) {
      return; // Don't allow editing if time has ended
    }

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
                        style: TextStyle(fontSize: 14, color: Colors.black),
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
                            style: TextStyle(color: Colors.deepPurple),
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
                            style: TextStyle(color: Colors.white),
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
    try {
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
    } catch (e) {
      debugPrint('Duration parsing error: $e');
      return Duration(hours: 1); // Default to 1 hour on error
    }
  }

  Future<void> _postData(DateTime selectedDate) async {
    // Check internet connection before making API call
    if (!_isConnected) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'No internet connection. Please check your connection and try again.',
            ),
            backgroundColor: Colors.grey,
          ),
        );
      }
      return;
    }

    // Don't allow update if consultant time has ended for today
    if (_hasConsultantTimeEnded) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Consultant time has ended. Update is no longer available for today.',
            ),
            backgroundColor: Colors.orange,
          ),
        );
      }
      return;
    }

    // Use ValueNotifier for button loading state
    _isButtonLoading.value = true;

    try {
      final prefs = await SharedPreferences.getInstance();
      final storedData = prefs.getString('loginData');
      final storeId = prefs.getInt('firstId').toString();

      String userAuthToken = '';
      if (storedData != null) {
        final Map<String, dynamic> loginMap = jsonDecode(storedData);
        final token = loginMap['UserAuthToken'];
        userAuthToken = token.toString();
      }

      // 🔹 Map status to code
      final visitStatusMap = {
        "Deferred": "4",
        "Leave": "5",
        "Cancel OP": "-1",
        "Stop Booking": "3",
      };
      final statusCode = visitStatusMap[selectedValue] ?? "4";

      // 🔹 Build startTime using selectedDate instead of DateTime.now()
      int hour = (_selectedHour ?? 8) % 12;
      if (_selectedAmPm == "PM") hour += 12;
      if (_selectedAmPm == "AM" && hour == 12) hour = 0; // Handle 12 AM case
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

      // 🔹 Format dates to match Postman format (MM-dd-yyyy HH:mm:ss)
      String formatDateTime(DateTime date) {
        return '${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}-${date.year} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}:00';
      }

      // 🔹 Prepare query parameters - CORRECTED PARAMETER NAMES
      Map<String, String> queryParams = {
        "VisitId": (widget.consultant["VisitId"] ?? "").toString(),
        "ScheduleId": (widget.consultant["ScheduleId"] ?? "").toString(),
        "VisitDate": formatDateTime(startTime), // Format as MM-dd-yyyy HH:mm:ss
        "VisitEndDate": formatDateTime(
          endTime,
        ), // Format as MM-dd-yyyy HH:mm:ss
        "VisitStatus": statusCode,
        "VisitRemarks": customReason.trim().isEmpty
            ? selectedReasonValue
            : customReason.trim(),
        "visitReason": selectedReasonValue,
        "LoginId": storeId ?? "",
        "LocationId": locationId, // Changed from locationid to LocationId
      };

      // 🔹 Add AllowedBooking parameter for Stop Booking
      if (selectedValue == "Stop Booking" &&
          stopBookingController.text.isNotEmpty) {
        queryParams["AllowedBooking"] = stopBookingController.text;
      }

      debugPrint("API Query Parameters: $queryParams");

      final apiUrl = Uri(
        scheme: "http",
        host: "111.93.118.27",
        port: 80,
        path: "/KmhInternalsApi/skyranger/v1/consultant/op/changes",
        queryParameters: queryParams,
      );

      debugPrint("Full API URL: $apiUrl");

      final appAuthToken = AppConstants.appAuthToken;

      HttpClient client = HttpClient();
      // Set a timeout for the request
      client.connectionTimeout = Duration(seconds: 30);

      HttpClientRequest request = await client.openUrl('POST', apiUrl);
      request.headers.contentType = ContentType.json;
      request.headers.add('Accept', 'application/json');
      request.headers.add(
        'AppAuthToken',
        appAuthToken,
        preserveHeaderCase: true,
      );
      request.headers.add('AuthToken', userAuthToken, preserveHeaderCase: true);
      request.headers.add(
        'registeredBy',
        storeId.toString(),
        preserveHeaderCase: true,
      );

      HttpClientResponse response = await request.close();
      final responseBody = await response.transform(utf8.decoder).join();

      debugPrint("API Response Status: ${response.statusCode}");
      debugPrint("API Response Body: $responseBody");

      // Handle different HTTP status codes
      if (response.statusCode >= 200 && response.statusCode < 300) {
        // Success response
        final decode = jsonDecode(responseBody);
        _handleSuccessResponse(decode);
      } else {
        // Handle different error status codes
        _handleErrorResponse(response.statusCode, responseBody);
      }
    } on SocketException catch (e) {
      // Network error
      _showErrorDialog(
        'Network Error',
        'Unable to connect to the server. Please check your internet connection.',
      );
      debugPrint('SocketException: $e');
    } on HttpException catch (e) {
      // HTTP protocol error
      _showErrorDialog(
        'HTTP Error',
        'An error occurred while communicating with the server.',
      );
      debugPrint('HttpException: $e');
    } on FormatException catch (e) {
      // JSON parsing error
      _showErrorDialog('Data Error', 'Invalid data received from the server.');
      debugPrint('FormatException: $e');
    } on TimeoutException catch (e) {
      // Request timeout
      _showErrorDialog(
        'Timeout Error',
        'The request timed out. Please try again.',
      );
      debugPrint('TimeoutException: $e');
    } on HandshakeException catch (e) {
      // SSL/TLS handshake error
      _showErrorDialog(
        'Security Error',
        'A secure connection could not be established.',
      );
      debugPrint('HandshakeException: $e');
    } on IOException catch (e) {
      // General I/O error
      _showErrorDialog(
        'I/O Error',
        'An error occurred while processing the request.',
      );
      debugPrint('IOException: $e');
    } on Exception catch (e) {
      // Any other exception
      _showErrorDialog(
        'Unexpected Error',
        'An unexpected error occurred. Please try again.',
      );
      debugPrint('Exception: $e');
    } finally {
      _isButtonLoading.value = false; // Always reset button loading state
    }
  }

  void _handleSuccessResponse(Map<String, dynamic> decode) {
    if ([
      "Deferred",
      "Leave",
      "Cancel OP",
      "Stop Booking",
    ].contains(selectedValue)) {
      if (context.mounted) {
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text("Success"),
            content: Text(decode["Text"] ?? "Schedule updated successfully"),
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
    } else {
      // Handle other statuses or show a generic success message
      if (context.mounted) {
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text("Success"),
            content: Text("Schedule updated successfully"),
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

  void _handleErrorResponse(int statusCode, String responseBody) {
    String title = 'Error';
    String message = 'An error occurred while processing your request.';

    switch (statusCode) {
      case 400:
        title = 'Bad Request';
        message =
            'The request was invalid. Please check your input and try again.';
        break;
      case 401:
        title = 'Unauthorized';
        message = 'Your session has expired. Please log in again.';
        break;
      case 403:
        title = 'Forbidden';
        message = 'You do not have permission to perform this action.';
        break;
      case 404:
        title = 'Not Found';
        message = 'The requested resource was not found.';
        break;
      case 500:
        title = 'Server Error';
        message = 'An internal server error occurred. Please try again later.';
        break;
      case 502:
        title = 'Bad Gateway';
        message =
            'The server is temporarily unavailable. Please try again later.';
        break;
      case 503:
        title = 'Service Unavailable';
        message =
            'The service is temporarily unavailable. Please try again later.';
        break;
      default:
        title = 'Error ($statusCode)';
        // Try to parse error message from response body
        try {
          final errorResponse = jsonDecode(responseBody);
          message =
              errorResponse['message'] ?? errorResponse['error'] ?? message;
        } catch (e) {
          debugPrint('Failed to parse error response: $e');
        }
        break;
    }

    _showErrorDialog(title, message);
  }

  void _showErrorDialog(String title, String message) {
    if (mounted) {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text("OK"),
            ),
          ],
        ),
      );
    }
  }

  // FIXED: Improved validation logic
  void _handleUpdate() async {
    debugPrint('Update button pressed');
    debugPrint('Selected Status: $selectedValue');
    debugPrint('Selected Reason: $selectedReasonValue');
    debugPrint('Custom Reason: $customReason');
    debugPrint('Stop Booking Value: ${stopBookingController.text}');

    // Don't allow update if consultant time has ended for today
    if (_hasConsultantTimeEnded) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Consultant time has ended. Update is no longer available for today.',
          ),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    // Reset all errors
    setState(() {
      statusError = reasonError = customReasonError = timeErrorText =
          durationErrorText = stopBookingError = null;
    });

    bool isFormValid = true;

    // Validate Status dropdown
    if (selectedValue == 'Select Status') {
      setState(() {
        statusError = 'Please select a Status';
      });
      isFormValid = false;
      debugPrint('Status validation failed');
    }

    // Validate Stop Booking input field
    if (selectedValue == "Stop Booking") {
      if (stopBookingController.text.isEmpty) {
        setState(() {
          stopBookingError = 'Please enter count';
        });
        isFormValid = false;
        debugPrint('Stop Booking validation failed - empty');
      } else if (!RegExp(r'^[0-9]+$').hasMatch(stopBookingController.text)) {
        setState(() {
          stopBookingError = 'Please enter valid numbers only';
        });
        isFormValid = false;
        debugPrint('Stop Booking validation failed - invalid format');
      }
    }

    // Validate Reason dropdown
    if (selectedReasonValue == 'Select Reason') {
      setState(() {
        reasonError = 'Please select a Reason';
      });
      isFormValid = false;
      debugPrint('Reason validation failed');
    }

    // Validate custom remarks if "Others" is selected
    if (selectedReasonValue == 'Others' && customReason.trim().isEmpty) {
      setState(() {
        customReasonError = 'Please enter reason';
      });
      isFormValid = false;
      debugPrint('Custom reason validation failed');
    }

    // Validate Deferred time & duration
    if (selectedValue == "Deferred") {
      if (_selectedHour == null ||
          _selectedMinute == null ||
          _selectedAmPm == null) {
        setState(() {
          timeErrorText = 'Please select OP Time';
        });
        isFormValid = false;
        debugPrint('Time validation failed');
      }

      if (selectedDurationValue == "Select OPDuration") {
        setState(() {
          durationErrorText = 'Please select OP Duration';
        });
        isFormValid = false;
        debugPrint('Duration validation failed');
      }
    }

    debugPrint('Form validation result: $isFormValid');

    // If everything is valid, proceed to post data
    if (isFormValid) {
      debugPrint('Calling API...');
      await _postData(widget.selectedDate);
    } else {
      debugPrint('Form validation failed, not calling API');
      // Show snackbar to indicate validation errors
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Please fix the errors above'),
          backgroundColor: Colors.orange,
        ),
      );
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
        backgroundColor: Colors.white,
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
                                Icon(
                                  Icons.wifi_off,
                                  color: Colors.white,
                                  size: 16,
                                ),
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
                            editedBy: widget.logId,
                          ),
                        ),

                        // Show message if consultant time has ended TODAY
                        if (_hasConsultantTimeEnded)
                          Container(
                            width: double.infinity,
                            padding: EdgeInsets.all(12),
                            margin: EdgeInsets.only(top: 16),
                            decoration: BoxDecoration(
                              color: Colors.grey[200],
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              'Consultant time has ended. Update is no longer available.',
                              style: TextStyle(
                                color: Colors.grey[700],
                                fontSize: 14,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ),

                        if (!_hasConsultantTimeEnded) ...[
                          SizedBox(height: size.height * 0.02),
                          AnimatedFancyDropdown(
                            selectedValue: selectedValue,
                            items: dropDownItemStatus,
                            isExpanded: currentlyExpandedIndex == 0,
                            onExpand: () {
                              setState(() {
                                currentlyExpandedIndex =
                                    (currentlyExpandedIndex == 0) ? null : 0;
                              });
                            },
                            onChanged: (val) {
                              setState(() {
                                selectedValue = val;
                                statusError = null;
                                stopBookingError = null;
                                currentlyExpandedIndex = null;

                                if (val != "Deferred") {
                                  // Reset deferred-specific fields
                                  _selectedHour = null;
                                  _selectedMinute = null;
                                  _selectedAmPm = null;
                                  selectedDurationValue = "Select OPDuration";
                                  timeErrorText = null;
                                  durationErrorText = null;
                                } else {
                                  // Initialize time when switching to Deferred
                                  _initializeTimeFromConsultant();
                                }
                              });
                            },
                          ),

                          if (statusError != null)
                            Padding(
                              padding: const EdgeInsets.only(left: 8, top: 4),
                              child: Text(
                                statusError!,
                                style: TextStyle(
                                  color: Colors.red,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          SizedBox(height: size.height * 0.01),

                          // Add Stop Booking input field when Stop Booking is selected
                          if (selectedValue == "Stop Booking") ...[
                            SizedBox(height: size.height * 0.02),
                            TextFormField(
                              controller: stopBookingController,
                              keyboardType: TextInputType.number,
                              maxLength: 2,
                              cursorColor: Colors.grey,
                              decoration: InputDecoration(
                                labelText: "Enter max count",
                                labelStyle: TextStyle(
                                  fontSize: 14,
                                  color: Colors.grey,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(
                                    color: Colors.grey.shade300,
                                  ),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(
                                    color: Colors.grey.shade300,
                                  ),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(
                                    color: Colors.grey.shade300,
                                  ),
                                ),
                                errorBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(color: Colors.red),
                                ),
                                focusedErrorBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(color: Colors.red),
                                ),
                                disabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(
                                    color: Colors.grey.shade300,
                                  ),
                                ),
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 16,
                                ),
                                filled: true,
                                fillColor: Colors.white,
                                counterText: "",
                                focusColor: Colors.black,
                              ),
                              style: TextStyle(
                                fontSize: 16,
                                color: Colors.black,
                              ),
                              onChanged: (value) {
                                setState(() {
                                  stopBookingError = null;
                                });
                              },
                              validator: (value) {
                                if (value!.length > 2) {
                                  return "Max 2 digits allowed";
                                }
                                return null;
                              },
                            ),
                            if (stopBookingError != null)
                              Padding(
                                padding: const EdgeInsets.only(left: 8, top: 4),
                                child: Text(
                                  stopBookingError!,
                                  style: TextStyle(
                                    color: Colors.red,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            SizedBox(height: size.height * 0.02),
                          ],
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
                                currentlyExpandedIndex =
                                    (currentlyExpandedIndex == 1) ? null : 1;
                              });
                            },
                            onChanged: (val) {
                              setState(() {
                                selectedReasonValue = val;
                                reasonError = null;
                                customReasonError = null;
                                if (val != 'Others') {
                                  customReason = '';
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
                                style: TextStyle(
                                  color: Colors.red,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          //=========================================REMARKS
                          Padding(
                            padding: const EdgeInsets.only(top: 12),
                            child: Container(
                              width: double.infinity,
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
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(16),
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
                                        hintText:
                                            selectedReasonValue == "Others"
                                            ? "Enter your remarks here..."
                                            : "Enter your remarks here... (optional)",
                                        hintStyle: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey,
                                        ),
                                        filled: true,
                                        fillColor: Colors.white,
                                        contentPadding:
                                            const EdgeInsets.symmetric(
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
                          SizedBox(height: size.height * 0.01),
                        ],
                      ],
                    ),
                  ),
          ),

          // Loading overlay for page-level loading (if needed)
          if (_isPageLoading)
            Container(
              color: Colors.black.withOpacity(0.3),
              child: Center(
                child: CircularProgressIndicator(
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.deepPurple),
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
          child: _EditButtons(
            isLoading: _isButtonLoading,
            hasConsultantTimeEnded: _hasConsultantTimeEnded,
            onUpdate: _handleUpdate,
            onCancel: () => Navigator.pop(context),
          ),
        ),
      ),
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
              style: TextStyle(color: Colors.red, fontSize: 12),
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
            padding: const EdgeInsets.only(left: 8, top: 0),
            child: Text(
              durationErrorText!,
              style: TextStyle(color: Colors.red, fontSize: 12),
            ),
          ),
      ],
    );
  }
}

// Separate widget for buttons to prevent unnecessary rebuilds
class _EditButtons extends StatefulWidget {
  final ValueNotifier<bool> isLoading;
  final bool hasConsultantTimeEnded;
  final VoidCallback onUpdate;
  final VoidCallback onCancel;

  const _EditButtons({
    required this.isLoading,
    required this.hasConsultantTimeEnded,
    required this.onUpdate,
    required this.onCancel,
  });

  @override
  State<_EditButtons> createState() => _EditButtonsState();
}

class _EditButtonsState extends State<_EditButtons> {
  @override
  Widget build(BuildContext context) {
    if (widget.hasConsultantTimeEnded) {
      return _buildCancelButtonOnly();
    }

    return ValueListenableBuilder<bool>(
      valueListenable: widget.isLoading,
      builder: (context, isLoading, child) {
        return Row(
          children: [
            Expanded(
              child: ElevatedButton(
                onPressed: isLoading ? null : widget.onUpdate,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.deepPurple,
                  foregroundColor: Colors.white,
                  padding: EdgeInsets.symmetric(vertical: 14),
                ),
                child: isLoading
                    ? SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            Colors.white,
                          ),
                        ),
                      )
                    : Text("Update"),
              ),
            ),
            SizedBox(width: 16),
            Expanded(
              child: ElevatedButton(
                onPressed: isLoading ? null : widget.onCancel,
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
      },
    );
  }

  Widget _buildCancelButtonOnly() {
    return ElevatedButton(
      onPressed: widget.onCancel,
      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.deepPurple,
        foregroundColor: Colors.white,
        padding: EdgeInsets.symmetric(vertical: 14),
      ),
      child: Text("Cancel"),
    );
  }
}
