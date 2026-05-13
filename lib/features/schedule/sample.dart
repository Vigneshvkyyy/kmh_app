import 'dart:async';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class PatientButtonConfig {
  final Map<String, dynamic>? mainButton;
  final List<Map<String, dynamic>> swipeActions;

  PatientButtonConfig({required this.mainButton, required this.swipeActions});
}

class PatientListPage2 extends StatefulWidget {
  final String doctorName;
  final String specialization;
  final String date;
  final String time;
  final List<Map<String, dynamic>> patients;
  final String appointmentId;
  final String physicianVisitId;

  const PatientListPage2({
    super.key,
    required this.doctorName,
    required this.specialization,
    required this.date,
    required this.time,
    required this.patients,
    required this.appointmentId,
    required this.physicianVisitId,
  });

  @override
  State<PatientListPage2> createState() => _PatientListPageState();
}

class _PatientListPageState extends State<PatientListPage2>
    with TickerProviderStateMixin {
  late final ScrollController _scrollController;

  late AnimationController _animationController;
  late AnimationController _headerAnimationController;
  late Animation<double> _headerScaleAnimation;
  late Animation<Offset> _headerSlideAnimation;

  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  String _searchQuery = '';
  String _selectedFilter = 'All';
  bool _showFilters = false;
  bool _isRefreshing = false;

  double _appBarOpacity = 1.0;
  double _appBarHeight = 90;
  bool _isScrolled = false;

  bool _isLoading = true;
  String? _openCardId;

  final Color primaryPurple = const Color(0xFF673AB7);
  final Color primaryDarkPurple = const Color(0xFF512DA8);
  final Color successGreen = const Color(0xFF2E7D32);
  final Color warningOrange = const Color(0xFFED6C02);
  final Color infoBlue = const Color(0xFF0288D1);
  final Color textPrimary = const Color(0xFF1E293B);
  final Color textSecondary = const Color(0xFF64748B);
  final Color textLight = const Color(0xFF94A3B8);
  final Color backgroundLight = const Color(0xFFF8FAFC);
  final Color cardBackground = Colors.white;
  final Color greyBorder = const Color(0xFFE2E8F0);
  final Color greyBackground = const Color(0xFFF1F5F9);

  List<Map<String, dynamic>> _dummyPatients = [];

  // Priority order for sorting patients
  int _getStatusPriority(String status) {
    switch (status.toLowerCase().trim()) {
      case 'check-in':
      case 'checked-in':
        return 1;
      case 'pause':
      case 'paused':
        return 1;
      case 'visited':
        return 2;
      case 'arrived':
        return 2;
      case 'walk-in':
        return 2;
      case 'no show':
        return 3;
      case 'check-out':
      case 'checked-out':
        return 4;
      case 'not visited':
        return 4;
      default:
        return 4;
    }
  }

  // Sort patients by priority and then by time
  List<Map<String, dynamic>> get _sortedPatients {
    final List<Map<String, dynamic>> sorted = List.from(_dummyPatients);
    sorted.sort((a, b) {
      String statusA = a['att_Status']?.toString() ?? 'Not Visited';
      String statusB = b['att_Status']?.toString() ?? 'Not Visited';

      int priorityA = _getStatusPriority(statusA);
      int priorityB = _getStatusPriority(statusB);

      if (priorityA != priorityB) {
        return priorityA.compareTo(priorityB);
      }

      String timeA = a['approxOPTime']?.toString() ?? '';
      String timeB = b['approxOPTime']?.toString() ?? '';
      return timeA.compareTo(timeB);
    });
    return sorted;
  }

  List<Map<String, dynamic>> get filteredPatients {
    List<Map<String, dynamic>> patients = _sortedPatients;

    if (patients.isEmpty) return [];

    if (_searchQuery.isEmpty && _selectedFilter == 'All') return patients;

    return patients.where((patient) {
      String name = patient['patientName']?.toString() ?? '';
      String uhid = patient['uhid']?.toString() ?? '';
      String mobile = patient['mobileNo']?.toString() ?? '';

      bool matchesSearch =
          _searchQuery.isEmpty ||
          name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          uhid.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          mobile.contains(_searchQuery);

      bool matchesFilter =
          _selectedFilter == 'All' ||
          (_selectedFilter == 'New' &&
              (patient['uhid'] == null ||
                  patient['uhid'].toString().isEmpty ||
                  patient['uhid'] == 0)) ||
          (_selectedFilter == 'Appointment' &&
              patient['bookingMode'] == 'Appointment') ||
          (_selectedFilter == 'Walk-in' &&
              patient['bookingMode'] == 'Walk-In') ||
          (_selectedFilter == 'Visited' &&
              patient['att_Status'] == 'Visited') ||
          (_selectedFilter == 'Consultation' &&
              patient['purposeofVisit'] == 'C') ||
          (_selectedFilter == 'Review' && patient['purposeofVisit'] == 'F');

      return matchesSearch && matchesFilter;
    }).toList();
  }

  int get totalPatients => _dummyPatients.length;

  @override
  void initState() {
    super.initState();

    _scrollController = ScrollController();
    _scrollController.addListener(_onScroll);

    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );

    _headerAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );

    _headerScaleAnimation = Tween<double>(begin: 0.95, end: 1.0).animate(
      CurvedAnimation(
        parent: _headerAnimationController,
        curve: Curves.easeOutBack,
      ),
    );

    _headerSlideAnimation =
        Tween<Offset>(begin: const Offset(0, -0.2), end: Offset.zero).animate(
          CurvedAnimation(
            parent: _headerAnimationController,
            curve: Curves.easeOutCubic,
          ),
        );

    _animationController.forward();
    _headerAnimationController.forward();

    _searchController.addListener(_onSearchChanged);
    _searchFocusNode.addListener(() {});

    _loadDummyData();
  }

  void _onScroll() {
    final scrollOffset = _scrollController.offset;
    final scrolled = scrollOffset > 20;

    if (scrolled != _isScrolled) {
      setState(() {
        _isScrolled = scrolled;
        _appBarHeight = scrolled ? 70 : 90;
        _appBarOpacity = scrolled ? 0.95 : 1.0;
      });
    }
  }

  void _onSearchChanged() {
    setState(() {
      _searchQuery = _searchController.text;
    });
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _animationController.dispose();
    _headerAnimationController.dispose();
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  String _extractFirstName(String fullName) {
    String name = fullName;
    List<String> titles = ['Mr.', 'Mrs.', 'Ms.', 'Dr.', 'M/s.', 'M/s'];

    for (String title in titles) {
      if (name.startsWith(title)) {
        name = name.substring(title.length).trim();
        break;
      }
    }

    List<String> nameParts = name.split(' ');
    if (nameParts.isNotEmpty && nameParts[0].isNotEmpty) {
      return nameParts[0];
    }

    return name.isNotEmpty ? name[0] : '?';
  }

  String _extractTimeFromApprox(String? approx) {
    if (approx == null || approx.isEmpty) return 'No Slot';
    try {
      final parts = approx.split(' ');
      if (parts.length >= 2) {
        return parts[1];
      }
      return approx;
    } catch (e) {
      return approx;
    }
  }

  String _getPatientId(Map<String, dynamic> patient) {
    return (patient['opAppointmentID'] ??
            patient['patientId'] ??
            patient['uhid'] ??
            '')
        .toString();
  }

  // Get sequence number for bill number
  int _getBillSequence(Map<String, dynamic> patient) {
    String billNumber = patient['billNumber']?.toString() ?? '';
    String patientId = _getPatientId(patient);

    if (billNumber.isEmpty || billNumber == '0' || billNumber == 'null') {
      return 0;
    }

    int count = 0;
    for (var p in _dummyPatients) {
      if (p['billNumber']?.toString() == billNumber) {
        count++;
        if (_getPatientId(p) == patientId) break;
      }
    }

    return count;
  }

  // Button Configuration Logic
  PatientButtonConfig _getButtonConfig(Map<String, dynamic> patient) {
    int attendedStatus = patient['attendedStatus'] ?? -1;
    String attStatus = patient['att_Status']?.toString() ?? 'Not Visited';
    String billNumber = patient['billNumber']?.toString() ?? '';

    Map<String, dynamic>? mainButton;
    List<Map<String, dynamic>> swipeActions = [];

    // CHECK FOR NO SHOW STATUS - Show Arrived and Not Visited buttons
    if (attStatus.toLowerCase().trim() == 'no show') {
      mainButton = null; // No main button for No Show
      swipeActions = [
        {'label': 'Arrived', 'icon': Icons.login_rounded, 'color': infoBlue},
        {
          'label': 'Not Visited',
          'icon': Icons.person_off_rounded,
          'color': textSecondary,
        },
      ];
      return PatientButtonConfig(
        mainButton: mainButton,
        swipeActions: swipeActions,
      );
    }

    // CHECK FOR CHECK-OUT
    if (attendedStatus == 2 || attStatus.toLowerCase().trim() == 'check-out') {
      mainButton = null;
      return PatientButtonConfig(
        mainButton: mainButton,
        swipeActions: swipeActions,
      );
    }

    // CHECK FOR NOT VISITED (No bill)
    if (attStatus.toLowerCase().trim() == 'not visited' &&
        (billNumber.isEmpty || billNumber == 'null')) {
      mainButton = null;
      return PatientButtonConfig(
        mainButton: mainButton,
        swipeActions: swipeActions,
      );
    }

    // Normal cases based on attendedStatus
    switch (attendedStatus) {
      case -1: // Not Visited with bill
        mainButton = {
          'label': 'Not Visited',
          'icon': Icons.person_off_rounded,
          'color': textSecondary,
          'isBadge': true,
        };
        break;

      case 0: // Arrived
        mainButton = {
          'label': 'Arrived',
          'icon': Icons.login_rounded,
          'color': infoBlue,
        };
        swipeActions = [
          {
            'label': 'Check-In',
            'icon': Icons.assignment_turned_in_rounded,
            'color': successGreen,
          },
        ];
        break;

      case 1: // Check-In
        mainButton = {
          'label': 'Check-In',
          'icon': Icons.assignment_turned_in_rounded,
          'color': successGreen,
        };
        swipeActions = [
          {
            'label': 'Pause',
            'icon': Icons.pause_circle_outline,
            'color': warningOrange,
          },
          {
            'label': 'Check-Out',
            'icon': Icons.logout_rounded,
            'color': warningOrange,
            'showDialog': true,
          },
        ];
        break;

      case 6: // Pause
        mainButton = {
          'label': 'Pause',
          'icon': Icons.pause_circle_outline,
          'color': warningOrange,
        };
        swipeActions = [
          {
            'label': 'Check-In',
            'icon': Icons.assignment_turned_in_rounded,
            'color': successGreen,
          },
          {
            'label': 'Check-Out',
            'icon': Icons.logout_rounded,
            'color': warningOrange,
            'showDialog': true,
          },
        ];
        break;

      default:
        mainButton = {
          'label': 'Arrived',
          'icon': Icons.login_rounded,
          'color': infoBlue,
        };
        swipeActions = [
          {
            'label': 'Check-In',
            'icon': Icons.assignment_turned_in_rounded,
            'color': successGreen,
          },
        ];
    }

    return PatientButtonConfig(
      mainButton: mainButton,
      swipeActions: swipeActions,
    );
  }

  bool _shouldHideBottomButtons(Map<String, dynamic> patient) {
    int attendedStatus = patient['attendedStatus'] ?? -1;
    String attStatus = patient['att_Status']?.toString() ?? '';
    String billNumber = patient['billNumber']?.toString() ?? '';

    if (attendedStatus == 2 || attStatus.toLowerCase().trim() == 'check-out') {
      return true;
    }

    if (attStatus.toLowerCase().trim() == 'not visited' &&
        (billNumber.isEmpty || billNumber == 'null')) {
      return true;
    }

    // No Show should show buttons
    if (attStatus.toLowerCase().trim() == 'no show') {
      return false;
    }

    return false;
  }

  Widget _buildPatientCardWithNewLogic(Map<String, dynamic> patient) {
    final config = _getButtonConfig(patient);
    return _buildPatientCardContent(
      patient,
      config.mainButton,
      config.swipeActions,
      hideBottomButtons: _shouldHideBottomButtons(patient),
    );
  }

  Widget _buildPatientCardContent(
    Map<String, dynamic> patient,
    Map<String, dynamic>? mainButton,
    List<Map<String, dynamic>> extraButtons, {
    bool hideBottomButtons = false,
  }) {
    String name = patient['patientName']?.toString() ?? 'Unknown Patient';
    String firstName = _extractFirstName(name);
    String uhid = patient['uhid']?.toString() ?? '';
    String age1 = patient['age1']?.toString() ?? '0 Years';
    String gender = patient['gender']?.toString() ?? 'Male';
    String genderShort = gender.isNotEmpty ? gender[0].toUpperCase() : ' ';
    String billNumber = patient['billNumber']?.toString() ?? '0';
    String bookingMode = patient['bookingMode']?.toString() ?? 'Walk-In';
    String purposeofVisit = patient['purposeofVisit']?.toString() ?? 'C';

    String attStatusDisplay =
        patient['att_Status']?.toString() ?? 'Not Visited';
    bool isNewPatient = uhid.isEmpty || uhid == '0' || uhid == 'null';
    String opTimings = patient['opTimings']?.toString() ?? '';
    String displayTimeSlot = opTimings.isNotEmpty
        ? opTimings
        : _extractTimeFromApprox(patient['approxOPTime']?.toString());

    // For No Show, don't show any action buttons except VITALS
    bool isNoShow = attStatusDisplay.toLowerCase().trim() == 'no show';

    // Get bill sequence number
    int billSequence = _getBillSequence(patient);

    // Display booking mode - if empty, show "U/N"
    String displayBookingMode = bookingMode.isEmpty ? 'U/N' : bookingMode;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _showPatientDetails(patient),
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: cardBackground,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isNewPatient ? primaryPurple.withOpacity(0.3) : greyBorder,
              width: isNewPatient ? 1.5 : 1,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.02),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _buildPatientAvatar(patient, firstName, isNewPatient),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                name,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: textPrimary,
                                  letterSpacing: -0.2,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (isNewPatient)
                              Container(
                                margin: const EdgeInsets.only(left: 4),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: primaryPurple.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: primaryPurple.withOpacity(0.3),
                                    width: 0.5,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.fiber_new_rounded,
                                      size: 10,
                                      color: primaryPurple,
                                    ),
                                    const SizedBox(width: 2),
                                    Text(
                                      'NEW',
                                      style: TextStyle(
                                        fontSize: 8,
                                        fontWeight: FontWeight.w700,
                                        color: primaryPurple,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            Container(
                              margin: const EdgeInsets.only(left: 6),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: _getStatusColorByString(
                                  attStatusDisplay,
                                ).withOpacity(0.1),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: _getStatusColorByString(
                                    attStatusDisplay,
                                  ).withOpacity(0.5),
                                ),
                              ),
                              child: Text(
                                attStatusDisplay,
                                style: TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w700,
                                  color: _getStatusColorByString(
                                    attStatusDisplay,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: greyBackground,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                isNewPatient ? 'UHID: Pending' : 'UHID: $uhid',
                                style: TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w600,
                                  color: isNewPatient
                                      ? warningOrange
                                      : textSecondary,
                                ),
                              ),
                            ),
                            _buildInfoChip(
                              Icons.cake_rounded,
                              "$genderShort /",
                              age1,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: greyBackground,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.access_time_rounded,
                            size: 12,
                            color: textSecondary,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              displayTimeSlot,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(width: 1, height: 16, color: greyBorder),
                    Expanded(
                      flex: 2,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Icon(
                            Icons.receipt_rounded,
                            size: 12,
                            color: textSecondary,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              billNumber != '0' &&
                                      billNumber != 'null' &&
                                      billNumber.isNotEmpty
                                  ? 'Bill: $billNumber($billSequence)'
                                  : 'No Bill',
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: greyBackground,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.start,
                        children: [
                          Text(
                            "Mode: ",
                            style: TextStyle(
                              fontSize: 11,
                              color: textLight,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          Flexible(
                            child: Text(
                              displayBookingMode,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: displayBookingMode == 'Appointment'
                                    ? infoBlue
                                    : displayBookingMode == 'U/N'
                                    ? textLight
                                    : warningOrange,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(width: 1, height: 16, color: greyBorder),
                    Expanded(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Text(
                            "Type: ",
                            style: TextStyle(
                              fontSize: 11,
                              color: textLight,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          Flexible(
                            child: Text(
                              purposeofVisit == 'C'
                                  ? 'Consultation'
                                  : 'Follow-up',
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: purposeofVisit == 'C'
                                    ? primaryPurple
                                    : successGreen,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              // Bottom buttons - Always show for No Show (only VITALS)
              if (!hideBottomButtons || isNoShow) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () => _showVitalsDialog(patient),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            color: primaryPurple.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(25),
                            border: Border.all(
                              color: primaryPurple.withOpacity(0.3),
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.monitor_heart,
                                color: primaryPurple,
                                size: 16,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'VITALS',
                                style: TextStyle(
                                  color: primaryPurple,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    // Show action buttons from swipeActions (for No Show)
                    if (extraButtons.isNotEmpty) ...[
                      ...extraButtons.map((action) {
                        return Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            child: GestureDetector(
                              onTap: () {
                                _handleButtonAction(
                                  patient,
                                  action['label'],
                                  showDialog: action['showDialog'] ?? false,
                                );
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: (action['color'] as Color).withOpacity(
                                    0.1,
                                  ),
                                  borderRadius: BorderRadius.circular(25),
                                  border: Border.all(
                                    color: (action['color'] as Color)
                                        .withOpacity(0.3),
                                  ),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      action['icon'],
                                      color: action['color'],
                                      size: 16,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      action['label'],
                                      style: TextStyle(
                                        color: action['color'],
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ] else if (mainButton != null) ...[
                      Expanded(child: _buildMainButton(patient, mainButton)),
                    ],
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Color _getStatusColorByString(String status) {
    switch (status.toLowerCase().trim()) {
      case 'arrived':
      case 'walk-in':
        return infoBlue;
      case 'check-in':
      case 'checked-in':
        return successGreen;
      case 'check-out':
      case 'checked-out':
      case 'visited':
        return successGreen;
      case 'pause':
      case 'paused':
        return warningOrange;
      case 'not visited':
        return warningOrange;
      case 'no show':
        return Colors.red.shade400;
      default:
        return textSecondary;
    }
  }

  Widget _buildMainButton(
    Map<String, dynamic> patient,
    Map<String, dynamic> buttonConfig,
  ) {
    final String label = buttonConfig['label'];
    final IconData icon = buttonConfig['icon'];
    final Color color = buttonConfig['color'];

    return GestureDetector(
      onTap: () {
        _handleButtonAction(patient, label);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(25),
          border: Border.all(color: color.withOpacity(0.3)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 16),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPatientAvatar(
    Map<String, dynamic> patient,
    String firstName,
    bool isNewPatient,
  ) {
    String initial = firstName.isNotEmpty ? firstName[0].toUpperCase() : '?';

    return Container(
      width: 45,
      height: 45,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isNewPatient
              ? [warningOrange.withOpacity(0.2), primaryPurple.withOpacity(0.1)]
              : [
                  primaryPurple.withOpacity(0.2),
                  primaryDarkPurple.withOpacity(0.1),
                ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(14),
        border: isNewPatient
            ? Border.all(color: warningOrange.withOpacity(0.3), width: 1)
            : null,
      ),
      child: Center(
        child: Text(
          initial,
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: isNewPatient ? warningOrange : primaryPurple,
          ),
        ),
      ),
    );
  }

  Widget _buildInfoChip(
    IconData icon,
    String text1,
    String text, {
    bool isHighlighted = false,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: greyBackground,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 10,
            color: isHighlighted ? primaryPurple : textSecondary,
          ),
          const SizedBox(width: 2),
          Text(
            text1,
            style: TextStyle(
              fontSize: 9,
              fontWeight: isHighlighted ? FontWeight.w600 : FontWeight.w500,
              color: isHighlighted ? primaryPurple : textSecondary,
            ),
          ),
          const SizedBox(width: 2),
          Text(
            text,
            style: TextStyle(
              fontSize: 9,
              fontWeight: isHighlighted ? FontWeight.w600 : FontWeight.w500,
              color: isHighlighted ? primaryPurple : textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  void _handleButtonAction(
    Map<String, dynamic> patient,
    String actionLabel, {
    bool showDialog = false,
  }) {
    // Check-Out always needs confirmation dialog
    if (actionLabel == 'Check-Out') {
      _showCheckOutConfirmation(patient, actionLabel);
      return;
    }

    // MODIFIED: Arrived and Not Visited now also show confirmation dialog like Pause
    if (actionLabel == 'Arrived' ||
        actionLabel == 'Not Visited' ||
        actionLabel == 'Check-In' ||
        actionLabel == 'Pause') {
      _showStatusConfirmationDialog(patient, actionLabel);
      return;
    }

    // Any other action - direct update
    _updatePatientStatus(patient, actionLabel);
  }

  void _showStatusConfirmationDialog(
    Map<String, dynamic> patient,
    String actionLabel,
  ) {
    Color dialogColor;
    IconData dialogIcon;

    switch (actionLabel) {
      case 'Check-In':
        dialogColor = successGreen;
        dialogIcon = Icons.assignment_turned_in_rounded;
        break;
      case 'Pause':
        dialogColor = warningOrange;
        dialogIcon = Icons.pause_circle_outline;
        break;
      case 'Arrived':
        dialogColor = infoBlue;
        dialogIcon = Icons.login_rounded;
        break;
      case 'Not Visited':
        dialogColor = textSecondary;
        dialogIcon = Icons.person_off_rounded;
        break;
      default:
        dialogColor = primaryPurple;
        dialogIcon = Icons.info_outline;
    }

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) {
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          elevation: 0,
          backgroundColor: Colors.transparent,
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: dialogColor.withOpacity(0.2),
                  blurRadius: 20,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: dialogColor.withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(dialogIcon, color: dialogColor, size: 40),
                ),
                const SizedBox(height: 20),
                Text(
                  'Confirmation',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Do you want to mark\n${patient['patientName'] ?? 'Patient'} as $actionLabel?',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 15,
                    color: textSecondary,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () {
                          Navigator.pop(dialogContext);
                        },
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          side: BorderSide(color: greyBorder),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: Text(
                          'No',
                          style: TextStyle(
                            color: textSecondary,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.pop(dialogContext);
                          Future.microtask(() {
                            if (mounted) {
                              _updatePatientStatus(patient, actionLabel);
                            }
                          });
                        },
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          backgroundColor: dialogColor,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: Text(
                          'Yes',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _updatePatientStatus(Map<String, dynamic> patient, String actionLabel) {
    if (!mounted) return;

    setState(() {
      switch (actionLabel) {
        case 'Arrived':
          patient['attendedStatus'] = 0;
          patient['att_Status'] = 'Arrived';
          break;
        case 'Check-In':
          patient['attendedStatus'] = 1;
          patient['att_Status'] = 'Check-In';
          break;
        case 'Pause':
          patient['attendedStatus'] = 6;
          patient['att_Status'] = 'Paused';
          break;
        case 'Not Visited':
          patient['attendedStatus'] = -1;
          patient['att_Status'] = 'Not Visited';
          break;
      }
    });

    if (mounted) {
      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${patient['patientName']} marked as $actionLabel'),
          backgroundColor: primaryPurple,
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  void _showCheckOutConfirmation(
    Map<String, dynamic> patient,
    String actionLabel,
  ) {
    Map<String, bool> prescribedServices = {
      'Pharmacy': false,
      'Lab': false,
      'Imaging': false,
      'IP': false,
      'None': false,
    };

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
              contentPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              title: Row(
                children: [
                  Icon(
                    Icons.warning_amber_rounded,
                    color: warningOrange,
                    size: 28,
                  ),
                  const SizedBox(width: 12),
                  const Text(
                    'Check-Out',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Do You Want to Reschedule?',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: greyBackground,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Prescribed:',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: textPrimary,
                          ),
                        ),
                        const SizedBox(height: 12),
                        ...prescribedServices.keys.map((service) {
                          return CheckboxListTile(
                            contentPadding: EdgeInsets.zero,
                            dense: true,
                            title: Text(
                              service,
                              style: const TextStyle(fontSize: 14),
                            ),
                            value: prescribedServices[service],
                            onChanged: (value) {
                              setDialogState(() {
                                if (service == 'None' && value == true) {
                                  for (var key in prescribedServices.keys) {
                                    prescribedServices[key] = false;
                                  }
                                  prescribedServices['None'] = true;
                                } else if (service != 'None') {
                                  prescribedServices[service] = value ?? false;
                                  prescribedServices['None'] = false;
                                } else {
                                  prescribedServices[service] = value ?? false;
                                }
                              });
                            },
                          );
                        }).toList(),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(dialogContext),
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(color: greyBorder),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                          child: Text(
                            'Cancel',
                            style: TextStyle(color: textSecondary),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () {
                            Navigator.pop(dialogContext);
                            Future.microtask(() {
                              if (mounted) {
                                setState(() {
                                  patient['attendedStatus'] = 2;
                                  patient['att_Status'] = 'Check-Out';
                                });
                                if (mounted) {
                                  ScaffoldMessenger.of(
                                    context,
                                  ).clearSnackBars();
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        '${patient['patientName']} marked as Check-Out',
                                      ),
                                      backgroundColor: primaryPurple,
                                      behavior: SnackBarBehavior.floating,
                                      duration: const Duration(seconds: 2),
                                    ),
                                  );
                                }
                              }
                            });
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: successGreen,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                          child: const Text('Yes'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () {
                            Navigator.pop(dialogContext);
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.red.shade400,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                          child: const Text('No'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _loadDummyData() {
    setState(() {
      _isLoading = true;
    });

    Future.delayed(const Duration(milliseconds: 500), () {
      setState(() {
        _dummyPatients = _getStaticDummyData();
        _isLoading = false;
      });
    });
  }

  List<Map<String, dynamic>> _getStaticDummyData() {
    return [
      {
        "opAppointmentID": 1569019,
        "opAssessmentID": 0,
        "opAssessmentStatus": 0,
        "physicianVisitId": 286753,
        "scheduleId": 8304,
        "patientId": 596278,
        "uhid": 604070,
        "mobileNo": "7358636443",
        "age": "",
        "age1": null,
        "patientName": "Mrs. PRIYANKA",
        "appointmentDate": "2026-04-27T00:00:00",
        "appointmentStatus": 0,
        "attendedStatus": 1,
        "visitPurpose": 0,
        "isPreBooked": 0,
        "refUId": 10002216,
        "refernceNumber": "C60401569019",
        "remarks": "",
        "attendedTime": "0001-01-01T00:00:00",
        "app_Status": "Walk-In",
        "att_Status": "Check-In",
        "purposeofVisit": "C",
        "consultantName": null,
        "opTimings": null,
        "createdOn": "2026-04-27T13:27:31.013",
        "createdUser": "Ms.Vidhyabharathi Balakrishnan",
        "modifiedUser": null,
        "referedBy": "Self",
        "rowNumber": 31,
        "hmsId": null,
        "approxOPTime": "04/27/2026 15:00:00",
        "procedures": null,
        "billNumber": "KMN2627OP37115",
        "billDate": "Apr 27 2026 11:59AM",
        "billedDate": "2026-04-27T11:59:51.707",
        "matchWith": null,
        "specialization": null,
        "modeOfBooking": 0,
        "bookingMode": "Walk-In",
        "day": 0,
        "month": null,
        "year": 0,
        "smsCount": null,
        "prescribed": null,
        "patientType": "Antenatal;Gynaecology",
        "gender": null,
        "sex": null,
        "address": null,
        "opdDocumentPath": null,
        "documentPath": "",
        "hasVitals": false,
        "admissionId": 3469684,
      },
      {
        "opAppointmentID": 1568762,
        "opAssessmentID": 0,
        "opAssessmentStatus": 0,
        "physicianVisitId": 286753,
        "scheduleId": 8304,
        "patientId": 476014,
        "uhid": 488598,
        "mobileNo": "9962316165",
        "age": "",
        "age1": "31 Years",
        "patientName": "Mrs. JAYANTHI",
        "appointmentDate": "2026-04-27T00:00:00",
        "appointmentStatus": 0,
        "attendedStatus": 6,
        "visitPurpose": 0,
        "isPreBooked": 0,
        "refUId": 10000697,
        "refernceNumber": "C60401568762",
        "remarks": "",
        "attendedTime": "0001-01-01T00:00:00",
        "app_Status": "Walk-In",
        "att_Status": "Paused",
        "purposeofVisit": "C",
        "consultantName": null,
        "opTimings": null,
        "createdOn": "2026-04-27T10:30:18.277",
        "createdUser": "Ms.Vidhyabharathi Balakrishnan",
        "modifiedUser": null,
        "referedBy": "Self",
        "rowNumber": 20,
        "hmsId": null,
        "approxOPTime": "04/27/2026 13:20:00",
        "procedures": null,
        "billNumber": "KMN2627OP36684",
        "billDate": "Apr 27 2026  9:55AM",
        "billedDate": "2026-04-27T09:55:17.057",
        "matchWith": null,
        "specialization": null,
        "modeOfBooking": 0,
        "bookingMode": "Walk-In",
        "day": 0,
        "month": null,
        "year": 0,
        "smsCount": null,
        "prescribed": null,
        "patientType": "Antenatal;Gynaecology",
        "gender": null,
        "sex": null,
        "address": null,
        "opdDocumentPath": null,
        "documentPath": "",
        "hasVitals": false,
        "admissionId": 3469270,
      },
      {
        "opAppointmentID": 0,
        "opAssessmentID": 0,
        "opAssessmentStatus": 0,
        "physicianVisitId": 286753,
        "scheduleId": 8304,
        "patientId": 1982,
        "uhid": 7821,
        "mobileNo": "9176640427",
        "age": "",
        "age1": "15 Years",
        "patientName": "Baby. HOSHIKA",
        "appointmentDate": "2026-04-27T11:42:32.503",
        "appointmentStatus": 0,
        "attendedStatus": 0,
        "visitPurpose": 0,
        "isPreBooked": 0,
        "refUId": 0,
        "refernceNumber": "",
        "remarks": "",
        "attendedTime": "0001-01-01T00:00:00",
        "app_Status": "Walk-In",
        "att_Status": "Walk-In",
        "purposeofVisit": "R",
        "consultantName": null,
        "opTimings": null,
        "createdOn": "2026-04-27T11:42:32.503",
        "createdUser": "",
        "modifiedUser": "",
        "referedBy": "",
        "rowNumber": 23,
        "hmsId": null,
        "approxOPTime": "04/27/2026 10:00:00",
        "procedures": null,
        "billNumber": "KMN2627OP37042",
        "billDate": "Apr 27 2026 11:42AM",
        "billedDate": "2026-04-27T11:42:32.503",
        "matchWith": null,
        "specialization": null,
        "modeOfBooking": 0,
        "bookingMode": "",
        "day": 0,
        "month": null,
        "year": 0,
        "smsCount": null,
        "prescribed": null,
        "patientType": "Antenatal;Gynaecology",
        "gender": null,
        "sex": null,
        "address": null,
        "opdDocumentPath": null,
        "documentPath": "",
        "hasVitals": false,
        "admissionId": 3469594,
      },
      {
        "opAppointmentID": 1568449,
        "opAssessmentID": 0,
        "opAssessmentStatus": 0,
        "physicianVisitId": 286753,
        "scheduleId": 8304,
        "patientId": 591301,
        "uhid": 599167,
        "mobileNo": "9629388268",
        "age": "",
        "age1": "31 Years",
        "patientName": "Mrs. ARIVAZHAGI ",
        "appointmentDate": "2026-04-27T11:40:00",
        "appointmentStatus": 0,
        "attendedStatus": 0,
        "visitPurpose": 0,
        "isPreBooked": 1,
        "refUId": 9999067,
        "refernceNumber": "C60401568449",
        "remarks": "c",
        "attendedTime": "0001-01-01T00:00:00",
        "app_Status": "Fixed",
        "att_Status": "Visited",
        "purposeofVisit": "C",
        "consultantName": null,
        "opTimings": null,
        "createdOn": "2026-04-26T17:09:31.427",
        "createdUser": "Ms.Stephi A",
        "modifiedUser": null,
        "referedBy": "Self",
        "rowNumber": 11,
        "hmsId": null,
        "approxOPTime": "04/27/2026 11:50:00",
        "procedures": null,
        "billNumber": "KMN2627OP37311",
        "billDate": "Apr 27 2026 12:49PM",
        "billedDate": "2026-04-27T12:49:58.723",
        "matchWith": null,
        "specialization": null,
        "modeOfBooking": 0,
        "bookingMode": "By Phone",
        "day": 0,
        "month": null,
        "year": 0,
        "smsCount": null,
        "prescribed": null,
        "patientType": "Antenatal;Gynaecology",
        "gender": null,
        "sex": null,
        "address": null,
        "opdDocumentPath": null,
        "documentPath": "",
        "hasVitals": false,
        "admissionId": 3469856,
      },
      {
        "opAppointmentID": 1568362,
        "opAssessmentID": 0,
        "opAssessmentStatus": 0,
        "physicianVisitId": 286753,
        "scheduleId": 8304,
        "patientId": 488497,
        "uhid": 500678,
        "mobileNo": "9944333591",
        "age": "",
        "age1": "40 Years",
        "patientName": "Mrs. KANAGAVALLI.C",
        "appointmentDate": "2026-04-27T11:30:00",
        "appointmentStatus": 0,
        "attendedStatus": 0,
        "visitPurpose": 0,
        "isPreBooked": 1,
        "refUId": 9998437,
        "refernceNumber": "C60401568362",
        "remarks": "Scan report consultant ",
        "attendedTime": "0001-01-01T00:00:00",
        "app_Status": "Fixed",
        "att_Status": "Visited",
        "purposeofVisit": "C",
        "consultantName": null,
        "opTimings": null,
        "createdOn": "2026-04-26T10:12:57.487",
        "createdUser": "Mr.OnLineUser",
        "modifiedUser": null,
        "referedBy": null,
        "rowNumber": 10,
        "hmsId": null,
        "approxOPTime": "04/27/2026 11:40:00",
        "procedures": null,
        "billNumber": "KMN2627OP37341",
        "billDate": "Apr 27 2026 12:59PM",
        "billedDate": "2026-04-27T12:59:17.02",
        "matchWith": null,
        "specialization": null,
        "modeOfBooking": 0,
        "bookingMode": "BookDrKmh.com",
        "day": 0,
        "month": null,
        "year": 0,
        "smsCount": null,
        "prescribed": null,
        "patientType": "Antenatal;Gynaecology",
        "gender": null,
        "sex": null,
        "address": null,
        "opdDocumentPath": null,
        "documentPath": "",
        "hasVitals": false,
        "admissionId": 3469909,
      },
      {
        "opAppointmentID": 1568608,
        "opAssessmentID": 0,
        "opAssessmentStatus": 0,
        "physicianVisitId": 286753,
        "scheduleId": 8304,
        "patientId": 541442,
        "uhid": 551937,
        "mobileNo": "7092000311",
        "age": "",
        "age1": "26 Years",
        "patientName": "Ms. SAAI LAKSHMI",
        "appointmentDate": "2026-04-27T12:20:00",
        "appointmentStatus": 0,
        "attendedStatus": 0,
        "visitPurpose": 0,
        "isPreBooked": 1,
        "refUId": 9999936,
        "refernceNumber": "C60401568608",
        "remarks": "c",
        "attendedTime": "0001-01-01T00:00:00",
        "app_Status": "Fixed",
        "att_Status": "Visited",
        "purposeofVisit": "C",
        "consultantName": null,
        "opTimings": null,
        "createdOn": "2026-04-27T07:48:17.553",
        "createdUser": "Ms.Stephi A",
        "modifiedUser": null,
        "referedBy": "Self",
        "rowNumber": 15,
        "hmsId": null,
        "approxOPTime": "04/27/2026 12:30:00",
        "procedures": null,
        "billNumber": "KMN2627OP37355",
        "billDate": "Apr 27 2026  1:01PM",
        "billedDate": "2026-04-27T13:01:51.497",
        "matchWith": null,
        "specialization": null,
        "modeOfBooking": 0,
        "bookingMode": "By Phone",
        "day": 0,
        "month": null,
        "year": 0,
        "smsCount": null,
        "prescribed": null,
        "patientType": "Antenatal;Gynaecology",
        "gender": null,
        "sex": null,
        "address": null,
        "opdDocumentPath": null,
        "documentPath": "",
        "hasVitals": false,
        "admissionId": 3469900,
      },
      {
        "opAppointmentID": 1568830,
        "opAssessmentID": 0,
        "opAssessmentStatus": 0,
        "physicianVisitId": 286753,
        "scheduleId": 8304,
        "patientId": 293609,
        "uhid": 308566,
        "mobileNo": "9884854629",
        "age": "",
        "age1": "45 Years",
        "patientName": "Mrs. SUGANTHI.M",
        "appointmentDate": "2026-04-27T13:10:00",
        "appointmentStatus": 0,
        "attendedStatus": 0,
        "visitPurpose": 0,
        "isPreBooked": 1,
        "refUId": 10001177,
        "refernceNumber": "C60401568830",
        "remarks": "c",
        "attendedTime": "0001-01-01T00:00:00",
        "app_Status": "Fixed",
        "att_Status": "Visited",
        "purposeofVisit": "C",
        "consultantName": null,
        "opTimings": null,
        "createdOn": "2026-04-27T11:27:55.447",
        "createdUser": "Ms.Stephi A",
        "modifiedUser": null,
        "referedBy": "",
        "rowNumber": 21,
        "hmsId": null,
        "approxOPTime": "04/27/2026 13:30:00",
        "procedures": null,
        "billNumber": "KMN2627OP37426",
        "billDate": "Apr 27 2026  1:24PM",
        "billedDate": "2026-04-27T13:24:09.993",
        "matchWith": null,
        "specialization": null,
        "modeOfBooking": 0,
        "bookingMode": "By Phone",
        "day": 0,
        "month": null,
        "year": 0,
        "smsCount": null,
        "prescribed": null,
        "patientType": "Antenatal;Gynaecology",
        "gender": null,
        "sex": null,
        "address": null,
        "opdDocumentPath": null,
        "documentPath": "",
        "hasVitals": false,
        "admissionId": 3469974,
      },
      {
        "opAppointmentID": 1564208,
        "opAssessmentID": 0,
        "opAssessmentStatus": 0,
        "physicianVisitId": 286753,
        "scheduleId": 8304,
        "patientId": 497388,
        "uhid": 509188,
        "mobileNo": "9940089429",
        "age": "",
        "age1": "26 Years",
        "patientName": "Ms.ANAGA R",
        "appointmentDate": "2026-04-27T10:00:00",
        "appointmentStatus": 0,
        "attendedStatus": 0,
        "visitPurpose": 0,
        "isPreBooked": 1,
        "refUId": 9971149,
        "refernceNumber": "C60401564208",
        "remarks": "Consultation",
        "attendedTime": "0001-01-01T00:00:00",
        "app_Status": "Fixed",
        "att_Status": "No Show",
        "purposeofVisit": "C",
        "consultantName": null,
        "opTimings": null,
        "createdOn": "2026-04-18T14:36:30.933",
        "createdUser": "Mr.Selvan",
        "modifiedUser": null,
        "referedBy": "Self",
        "rowNumber": 1,
        "hmsId": null,
        "approxOPTime": "04/27/2026 10:10:00",
        "procedures": null,
        "billNumber": "",
        "billDate": "-",
        "billedDate": null,
        "matchWith": null,
        "specialization": null,
        "modeOfBooking": 0,
        "bookingMode": "By Phone",
        "day": 0,
        "month": null,
        "year": 0,
        "smsCount": null,
        "prescribed": null,
        "patientType": "Antenatal;Gynaecology",
        "gender": null,
        "sex": null,
        "address": null,
        "opdDocumentPath": null,
        "documentPath": "",
        "hasVitals": false,
        "admissionId": 0,
      },
      {
        "opAppointmentID": 1567063,
        "opAssessmentID": 0,
        "opAssessmentStatus": 0,
        "physicianVisitId": 286753,
        "scheduleId": 8304,
        "patientId": 0,
        "uhid": 0,
        "mobileNo": "7339096428",
        "age": "",
        "age1": null,
        "patientName": "Mrs.Aishwarya R",
        "appointmentDate": "2026-04-27T10:10:00",
        "appointmentStatus": 0,
        "attendedStatus": 0,
        "visitPurpose": 0,
        "isPreBooked": 1,
        "refUId": 9989596,
        "refernceNumber": "C60401567063",
        "remarks": "General Checkup",
        "attendedTime": "0001-01-01T00:00:00",
        "app_Status": "Fixed",
        "att_Status": "No Show",
        "purposeofVisit": "C",
        "consultantName": null,
        "opTimings": null,
        "createdOn": "2026-04-24T00:42:44.41",
        "createdUser": "Mr.OnLineUser",
        "modifiedUser": null,
        "referedBy": null,
        "rowNumber": 2,
        "hmsId": null,
        "approxOPTime": "04/27/2026 10:20:00",
        "procedures": null,
        "billNumber": "",
        "billDate": "-",
        "billedDate": null,
        "matchWith": null,
        "specialization": null,
        "modeOfBooking": 0,
        "bookingMode": "BookDrKmh.com",
        "day": 0,
        "month": null,
        "year": 0,
        "smsCount": null,
        "prescribed": null,
        "patientType": "Antenatal;Gynaecology",
        "gender": null,
        "sex": null,
        "address": null,
        "opdDocumentPath": null,
        "documentPath": "",
        "hasVitals": false,
        "admissionId": 0,
      },
      {
        "opAppointmentID": 1567640,
        "opAssessmentID": 0,
        "opAssessmentStatus": 0,
        "physicianVisitId": 286753,
        "scheduleId": 8304,
        "patientId": 554029,
        "uhid": 563951,
        "mobileNo": "9840742384",
        "age": "",
        "age1": "34 Years",
        "patientName": "DIVYA.A",
        "appointmentDate": "2026-04-27T10:20:00",
        "appointmentStatus": 0,
        "attendedStatus": 0,
        "visitPurpose": 1,
        "isPreBooked": 1,
        "refUId": 9993808,
        "refernceNumber": "R60401567640",
        "remarks": "",
        "attendedTime": "0001-01-01T00:00:00",
        "app_Status": "Fixed",
        "att_Status": "No Show",
        "purposeofVisit": "R",
        "consultantName": null,
        "opTimings": null,
        "createdOn": "2026-04-24T19:53:01.98",
        "createdUser": "Ms.Nisha N",
        "modifiedUser": null,
        "referedBy": "IP Review",
        "rowNumber": 3,
        "hmsId": null,
        "approxOPTime": "04/27/2026 10:30:00",
        "procedures": null,
        "billNumber": "",
        "billDate": "-",
        "billedDate": null,
        "matchWith": null,
        "specialization": null,
        "modeOfBooking": 0,
        "bookingMode": "IP FollowUp",
        "day": 0,
        "month": null,
        "year": 0,
        "smsCount": null,
        "prescribed": null,
        "patientType": "Antenatal;Gynaecology",
        "gender": null,
        "sex": null,
        "address": null,
        "opdDocumentPath": null,
        "documentPath": "",
        "hasVitals": false,
        "admissionId": 0,
      },
      {
        "opAppointmentID": 1567969,
        "opAssessmentID": 0,
        "opAssessmentStatus": 0,
        "physicianVisitId": 286753,
        "scheduleId": 8304,
        "patientId": 549004,
        "uhid": 559164,
        "mobileNo": "9944157026",
        "age": "",
        "age1": "28 Years",
        "patientName": "Ms.SRIPRATHA R",
        "appointmentDate": "2026-04-27T10:40:00",
        "appointmentStatus": 0,
        "attendedStatus": 0,
        "visitPurpose": 0,
        "isPreBooked": 1,
        "refUId": 9995896,
        "refernceNumber": "C60401567969",
        "remarks": "c",
        "attendedTime": "0001-01-01T00:00:00",
        "app_Status": "Fixed",
        "att_Status": "No Show",
        "purposeofVisit": "C",
        "consultantName": null,
        "opTimings": null,
        "createdOn": "2026-04-25T12:33:36.567",
        "createdUser": "Ms.Ajiya Mary",
        "modifiedUser": null,
        "referedBy": "Self",
        "rowNumber": 6,
        "hmsId": null,
        "approxOPTime": "04/27/2026 11:00:00",
        "procedures": null,
        "billNumber": "",
        "billDate": "-",
        "billedDate": null,
        "matchWith": null,
        "specialization": null,
        "modeOfBooking": 0,
        "bookingMode": "By Phone",
        "day": 0,
        "month": null,
        "year": 0,
        "smsCount": null,
        "prescribed": null,
        "patientType": "Antenatal;Gynaecology",
        "gender": null,
        "sex": null,
        "address": null,
        "opdDocumentPath": null,
        "documentPath": "",
        "hasVitals": false,
        "admissionId": 0,
      },
      {
        "opAppointmentID": 1568191,
        "opAssessmentID": 0,
        "opAssessmentStatus": 0,
        "physicianVisitId": 286753,
        "scheduleId": 8304,
        "patientId": 0,
        "uhid": 0,
        "mobileNo": "9444336159",
        "age": "",
        "age1": null,
        "patientName": "Vipul Kumar Gupta, Chartered Engineer (I)",
        "appointmentDate": "2026-04-27T10:50:00",
        "appointmentStatus": 0,
        "attendedStatus": 0,
        "visitPurpose": 0,
        "isPreBooked": 1,
        "refUId": 9997414,
        "refernceNumber": "C60401568191",
        "remarks": "consultation",
        "attendedTime": "0001-01-01T00:00:00",
        "app_Status": "Fixed",
        "att_Status": "No Show",
        "purposeofVisit": "C",
        "consultantName": null,
        "opTimings": null,
        "createdOn": "2026-04-25T17:49:57.11",
        "createdUser": "Mr.ChatBot",
        "modifiedUser": null,
        "referedBy": null,
        "rowNumber": 7,
        "hmsId": null,
        "approxOPTime": "04/27/2026 11:10:00",
        "procedures": null,
        "billNumber": "",
        "billDate": "-",
        "billedDate": null,
        "matchWith": null,
        "specialization": null,
        "modeOfBooking": 0,
        "bookingMode": "U/N",
        "day": 0,
        "month": null,
        "year": 0,
        "smsCount": null,
        "prescribed": null,
        "patientType": "Antenatal;Gynaecology",
        "gender": null,
        "sex": null,
        "address": null,
        "opdDocumentPath": null,
        "documentPath": "",
        "hasVitals": false,
        "admissionId": 0,
      },
      {
        "opAppointmentID": 1568241,
        "opAssessmentID": 0,
        "opAssessmentStatus": 0,
        "physicianVisitId": 286753,
        "scheduleId": 8304,
        "patientId": 0,
        "uhid": 0,
        "mobileNo": "9677168478",
        "age": "",
        "age1": null,
        "patientName": "Mrs.Jayapriyaa Babu",
        "appointmentDate": "2026-04-27T11:10:00",
        "appointmentStatus": 0,
        "attendedStatus": 0,
        "visitPurpose": 0,
        "isPreBooked": 1,
        "refUId": 9997757,
        "refernceNumber": "C60401568241",
        "remarks": "Review",
        "attendedTime": "0001-01-01T00:00:00",
        "app_Status": "Fixed",
        "att_Status": "No Show",
        "purposeofVisit": "C",
        "consultantName": null,
        "opTimings": null,
        "createdOn": "2026-04-25T19:21:05.253",
        "createdUser": "Mr.OnLineUser",
        "modifiedUser": null,
        "referedBy": null,
        "rowNumber": 8,
        "hmsId": null,
        "approxOPTime": "04/27/2026 11:20:00",
        "procedures": null,
        "billNumber": "",
        "billDate": "-",
        "billedDate": null,
        "matchWith": null,
        "specialization": null,
        "modeOfBooking": 0,
        "bookingMode": "BookDrKmh.com",
        "day": 0,
        "month": null,
        "year": 0,
        "smsCount": null,
        "prescribed": null,
        "patientType": "Antenatal;Gynaecology",
        "gender": null,
        "sex": null,
        "address": null,
        "opdDocumentPath": null,
        "documentPath": "",
        "hasVitals": false,
        "admissionId": 0,
      },
      {
        "opAppointmentID": 1568280,
        "opAssessmentID": 0,
        "opAssessmentStatus": 0,
        "physicianVisitId": 286753,
        "scheduleId": 8304,
        "patientId": 213592,
        "uhid": 230077,
        "mobileNo": "8344150150",
        "age": "",
        "age1": "32 Years",
        "patientName": "Ms.BINGALA",
        "appointmentDate": "2026-04-27T11:20:00",
        "appointmentStatus": 0,
        "attendedStatus": 0,
        "visitPurpose": 0,
        "isPreBooked": 1,
        "refUId": 9997971,
        "refernceNumber": "C60401568280",
        "remarks": "Consultation ",
        "attendedTime": "0001-01-01T00:00:00",
        "app_Status": "Fixed",
        "att_Status": "No Show",
        "purposeofVisit": "C",
        "consultantName": null,
        "opTimings": null,
        "createdOn": "2026-04-25T20:57:26.98",
        "createdUser": "Ms.Jasper Shaalom J P",
        "modifiedUser": null,
        "referedBy": "Self",
        "rowNumber": 9,
        "hmsId": null,
        "approxOPTime": "04/27/2026 11:30:00",
        "procedures": null,
        "billNumber": "",
        "billDate": "-",
        "billedDate": null,
        "matchWith": null,
        "specialization": null,
        "modeOfBooking": 0,
        "bookingMode": "By Phone",
        "day": 0,
        "month": null,
        "year": 0,
        "smsCount": null,
        "prescribed": null,
        "patientType": "Antenatal;Gynaecology",
        "gender": null,
        "sex": null,
        "address": null,
        "opdDocumentPath": null,
        "documentPath": "",
        "hasVitals": false,
        "admissionId": 0,
      },
      {
        "opAppointmentID": 1568549,
        "opAssessmentID": 0,
        "opAssessmentStatus": 0,
        "physicianVisitId": 286753,
        "scheduleId": 8304,
        "patientId": 0,
        "uhid": 0,
        "mobileNo": "6381361153",
        "age": "",
        "age1": null,
        "patientName": "??",
        "appointmentDate": "2026-04-27T12:00:00",
        "appointmentStatus": 0,
        "attendedStatus": 0,
        "visitPurpose": 0,
        "isPreBooked": 1,
        "refUId": 9999369,
        "refernceNumber": "C60401568549",
        "remarks": "consultation",
        "attendedTime": "0001-01-01T00:00:00",
        "app_Status": "Fixed",
        "att_Status": "No Show",
        "purposeofVisit": "C",
        "consultantName": null,
        "opTimings": null,
        "createdOn": "2026-04-26T21:33:12.12",
        "createdUser": "Mr.ChatBot",
        "modifiedUser": null,
        "referedBy": null,
        "rowNumber": 13,
        "hmsId": null,
        "approxOPTime": "04/27/2026 12:10:00",
        "procedures": null,
        "billNumber": "",
        "billDate": "-",
        "billedDate": null,
        "matchWith": null,
        "specialization": null,
        "modeOfBooking": 0,
        "bookingMode": "U/N",
        "day": 0,
        "month": null,
        "year": 0,
        "smsCount": null,
        "prescribed": null,
        "patientType": "Antenatal;Gynaecology",
        "gender": null,
        "sex": null,
        "address": null,
        "opdDocumentPath": null,
        "documentPath": "",
        "hasVitals": false,
        "admissionId": 0,
      },
      {
        "opAppointmentID": 1568568,
        "opAssessmentID": 0,
        "opAssessmentStatus": 0,
        "physicianVisitId": 286753,
        "scheduleId": 8304,
        "patientId": 517776,
        "uhid": 528955,
        "mobileNo": "7418279963",
        "age": "",
        "age1": "27 Years",
        "patientName": "Ms.RUBAVATHY MUNUSAMY",
        "appointmentDate": "2026-04-27T12:10:00",
        "appointmentStatus": 0,
        "attendedStatus": 0,
        "visitPurpose": 0,
        "isPreBooked": 1,
        "refUId": 9999719,
        "refernceNumber": "C60401568568",
        "remarks": "c",
        "attendedTime": "0001-01-01T00:00:00",
        "app_Status": "Fixed",
        "att_Status": "No Show",
        "purposeofVisit": "C",
        "consultantName": null,
        "opTimings": null,
        "createdOn": "2026-04-27T01:37:13.16",
        "createdUser": "Mr.Vasanthakumar",
        "modifiedUser": null,
        "referedBy": "Self",
        "rowNumber": 14,
        "hmsId": null,
        "approxOPTime": "04/27/2026 12:20:00",
        "procedures": null,
        "billNumber": "",
        "billDate": "-",
        "billedDate": null,
        "matchWith": null,
        "specialization": null,
        "modeOfBooking": 0,
        "bookingMode": "By Phone",
        "day": 0,
        "month": null,
        "year": 0,
        "smsCount": null,
        "prescribed": null,
        "patientType": "Antenatal;Gynaecology",
        "gender": null,
        "sex": null,
        "address": null,
        "opdDocumentPath": null,
        "documentPath": "",
        "hasVitals": false,
        "admissionId": 0,
      },
      {
        "opAppointmentID": 1568630,
        "opAssessmentID": 0,
        "opAssessmentStatus": 0,
        "physicianVisitId": 286753,
        "scheduleId": 8304,
        "patientId": 0,
        "uhid": 0,
        "mobileNo": "9962437846",
        "age": "",
        "age1": null,
        "patientName": "Ms.PRIYANKA",
        "appointmentDate": "2026-04-27T12:30:00",
        "appointmentStatus": 0,
        "attendedStatus": 0,
        "visitPurpose": 0,
        "isPreBooked": 1,
        "refUId": 10000005,
        "refernceNumber": "C60401568630",
        "remarks": "c",
        "attendedTime": "0001-01-01T00:00:00",
        "app_Status": "Fixed",
        "att_Status": "No Show",
        "purposeofVisit": "C",
        "consultantName": null,
        "opTimings": null,
        "createdOn": "2026-04-27T08:27:50.817",
        "createdUser": "Ms.Elesabethrani Neppolian",
        "modifiedUser": null,
        "referedBy": "Self",
        "rowNumber": 16,
        "hmsId": null,
        "approxOPTime": "04/27/2026 12:40:00",
        "procedures": null,
        "billNumber": "",
        "billDate": "-",
        "billedDate": null,
        "matchWith": null,
        "specialization": null,
        "modeOfBooking": 0,
        "bookingMode": "By Phone",
        "day": 0,
        "month": null,
        "year": 0,
        "smsCount": null,
        "prescribed": null,
        "patientType": "Antenatal;Gynaecology",
        "gender": null,
        "sex": null,
        "address": null,
        "opdDocumentPath": null,
        "documentPath": "",
        "hasVitals": false,
        "admissionId": 0,
      },
      {
        "opAppointmentID": 1568692,
        "opAssessmentID": 0,
        "opAssessmentStatus": 0,
        "physicianVisitId": 286753,
        "scheduleId": 8304,
        "patientId": 0,
        "uhid": 0,
        "mobileNo": "9003567895",
        "age": "",
        "age1": null,
        "patientName": "Mrs.Preethi",
        "appointmentDate": "2026-04-27T12:50:00",
        "appointmentStatus": 0,
        "attendedStatus": 0,
        "visitPurpose": 0,
        "isPreBooked": 1,
        "refUId": 10000341,
        "refernceNumber": "C60401568692",
        "remarks": "Medical ",
        "attendedTime": "0001-01-01T00:00:00",
        "app_Status": "Fixed",
        "att_Status": "No Show",
        "purposeofVisit": "C",
        "consultantName": null,
        "opTimings": null,
        "createdOn": "2026-04-27T09:36:34.427",
        "createdUser": "Mr.OnLineUser",
        "modifiedUser": null,
        "referedBy": null,
        "rowNumber": 18,
        "hmsId": null,
        "approxOPTime": "04/27/2026 13:00:00",
        "procedures": null,
        "billNumber": "",
        "billDate": "-",
        "billedDate": null,
        "matchWith": null,
        "specialization": null,
        "modeOfBooking": 0,
        "bookingMode": "BookDrKmh.com",
        "day": 0,
        "month": null,
        "year": 0,
        "smsCount": null,
        "prescribed": null,
        "patientType": "Antenatal;Gynaecology",
        "gender": null,
        "sex": null,
        "address": null,
        "opdDocumentPath": null,
        "documentPath": "",
        "hasVitals": false,
        "admissionId": 0,
      },
      {
        "opAppointmentID": 1568703,
        "opAssessmentID": 0,
        "opAssessmentStatus": 0,
        "physicianVisitId": 286753,
        "scheduleId": 8304,
        "patientId": 586434,
        "uhid": 594599,
        "mobileNo": "7003067466",
        "age": "",
        "age1": "33 Years",
        "patientName": "Ms.SUSMITA DATTA",
        "appointmentDate": "2026-04-27T13:00:00",
        "appointmentStatus": 0,
        "attendedStatus": 0,
        "visitPurpose": 0,
        "isPreBooked": 1,
        "refUId": 10000381,
        "refernceNumber": "C60401568703",
        "remarks": "c s",
        "attendedTime": "0001-01-01T00:00:00",
        "app_Status": "Fixed",
        "att_Status": "No Show",
        "purposeofVisit": "C",
        "consultantName": null,
        "opTimings": null,
        "createdOn": "2026-04-27T09:44:58.657",
        "createdUser": "Ms.Vaina Shri",
        "modifiedUser": null,
        "referedBy": "Self",
        "rowNumber": 19,
        "hmsId": null,
        "approxOPTime": "04/27/2026 13:10:00",
        "procedures": null,
        "billNumber": "",
        "billDate": "-",
        "billedDate": null,
        "matchWith": null,
        "specialization": null,
        "modeOfBooking": 0,
        "bookingMode": "By Phone",
        "day": 0,
        "month": null,
        "year": 0,
        "smsCount": null,
        "prescribed": null,
        "patientType": "Antenatal;Gynaecology",
        "gender": null,
        "sex": null,
        "address": null,
        "opdDocumentPath": null,
        "documentPath": "",
        "hasVitals": false,
        "admissionId": 0,
      },
      {
        "opAppointmentID": 1568676,
        "opAssessmentID": 0,
        "opAssessmentStatus": 0,
        "physicianVisitId": 286753,
        "scheduleId": 8304,
        "patientId": 557034,
        "uhid": 566847,
        "mobileNo": "9003567895",
        "age": "",
        "age1": "32 Years",
        "patientName": "Mrs. PREETHI",
        "appointmentDate": "2026-04-27T12:40:00",
        "appointmentStatus": 0,
        "attendedStatus": 2,
        "visitPurpose": 0,
        "isPreBooked": 1,
        "refUId": 10000221,
        "refernceNumber": "C60401568676",
        "remarks": "Medical ",
        "attendedTime": "0001-01-01T00:00:00",
        "app_Status": "Fixed",
        "att_Status": "Check-Out",
        "purposeofVisit": "C",
        "consultantName": null,
        "opTimings": null,
        "createdOn": "2026-04-27T09:18:06.393",
        "createdUser": "Mr.OnLineUser",
        "modifiedUser": null,
        "referedBy": null,
        "rowNumber": 17,
        "hmsId": null,
        "approxOPTime": "04/27/2026 12:50:00",
        "procedures": null,
        "billNumber": "KMN2627OP36832",
        "billDate": "Apr 27 2026 10:48AM",
        "billedDate": "2026-04-27T10:48:54.95",
        "matchWith": null,
        "specialization": null,
        "modeOfBooking": 0,
        "bookingMode": "BookDrKmh.com",
        "day": 0,
        "month": null,
        "year": 0,
        "smsCount": null,
        "prescribed": null,
        "patientType": "Antenatal;Gynaecology",
        "gender": null,
        "sex": null,
        "address": null,
        "opdDocumentPath": null,
        "documentPath": "",
        "hasVitals": false,
        "admissionId": 3469409,
      },
      {
        "opAppointmentID": 1567704,
        "opAssessmentID": 0,
        "opAssessmentStatus": 0,
        "physicianVisitId": 286753,
        "scheduleId": 8304,
        "patientId": 278024,
        "uhid": 293091,
        "mobileNo": "8608801543",
        "age": "",
        "age1": "31 Years",
        "patientName": "Mrs. BHUVANESHWARI",
        "appointmentDate": "2026-04-27T10:30:00",
        "appointmentStatus": 0,
        "attendedStatus": 2,
        "visitPurpose": 1,
        "isPreBooked": 1,
        "refUId": 9994249,
        "refernceNumber": "R60401567704",
        "remarks": "",
        "attendedTime": "0001-01-01T00:00:00",
        "app_Status": "Fixed",
        "att_Status": "Check-Out",
        "purposeofVisit": "R",
        "consultantName": null,
        "opTimings": null,
        "createdOn": "2026-04-25T04:45:03.133",
        "createdUser": "Ms.Monika M",
        "modifiedUser": null,
        "referedBy": "IP Review",
        "rowNumber": 4,
        "hmsId": null,
        "approxOPTime": "04/27/2026 10:40:00",
        "procedures": null,
        "billNumber": "KMN2627OP36821",
        "billDate": "Apr 27 2026 10:45AM",
        "billedDate": "2026-04-27T10:45:47.213",
        "matchWith": null,
        "specialization": null,
        "modeOfBooking": 0,
        "bookingMode": "IP FollowUp",
        "day": 0,
        "month": null,
        "year": 0,
        "smsCount": null,
        "prescribed": null,
        "patientType": "Antenatal;Gynaecology",
        "gender": null,
        "sex": null,
        "address": null,
        "opdDocumentPath": null,
        "documentPath": "",
        "hasVitals": false,
        "admissionId": 3469393,
      },
      {
        "opAppointmentID": 1568839,
        "opAssessmentID": 0,
        "opAssessmentStatus": 0,
        "physicianVisitId": 286753,
        "scheduleId": 8304,
        "patientId": 574339,
        "uhid": 583028,
        "mobileNo": "9131498763",
        "age": "",
        "age1": "31 Years",
        "patientName": "Mrs. SHWETA",
        "appointmentDate": "2026-04-27T00:00:00",
        "appointmentStatus": 0,
        "attendedStatus": 2,
        "visitPurpose": 0,
        "isPreBooked": 0,
        "refUId": 10001197,
        "refernceNumber": "C60401568839",
        "remarks": "",
        "attendedTime": "0001-01-01T00:00:00",
        "app_Status": "Walk-In",
        "att_Status": "Check-Out",
        "purposeofVisit": "C",
        "consultantName": null,
        "opTimings": null,
        "createdOn": "2026-04-27T11:32:38.547",
        "createdUser": "Ms.Vidhyabharathi Balakrishnan",
        "modifiedUser": null,
        "referedBy": "Self",
        "rowNumber": 22,
        "hmsId": null,
        "approxOPTime": "04/27/2026 13:40:00",
        "procedures": null,
        "billNumber": "KMN2627OP36865",
        "billDate": "Apr 27 2026 10:56AM",
        "billedDate": "2026-04-27T10:56:54.82",
        "matchWith": null,
        "specialization": null,
        "modeOfBooking": 0,
        "bookingMode": "Walk-In",
        "day": 0,
        "month": null,
        "year": 0,
        "smsCount": null,
        "prescribed": null,
        "patientType": "Antenatal;Gynaecology",
        "gender": null,
        "sex": null,
        "address": null,
        "opdDocumentPath": null,
        "documentPath": "",
        "hasVitals": false,
        "admissionId": 3469440,
      },
      {
        "opAppointmentID": 1568540,
        "opAssessmentID": 0,
        "opAssessmentStatus": 0,
        "physicianVisitId": 286753,
        "scheduleId": 8304,
        "patientId": 253612,
        "uhid": 268741,
        "mobileNo": "7708557289",
        "age": "",
        "age1": "27 Years",
        "patientName": "Ms. PARAMESWARI",
        "appointmentDate": "2026-04-27T11:50:00",
        "appointmentStatus": 0,
        "attendedStatus": 2,
        "visitPurpose": 0,
        "isPreBooked": 1,
        "refUId": 9999341,
        "refernceNumber": "C60401568540",
        "remarks": "c",
        "attendedTime": "0001-01-01T00:00:00",
        "app_Status": "Fixed",
        "att_Status": "Check-Out",
        "purposeofVisit": "C",
        "consultantName": null,
        "opTimings": null,
        "createdOn": "2026-04-26T20:45:18.777",
        "createdUser": "Ms.Ajiya Mary",
        "modifiedUser": null,
        "referedBy": "",
        "rowNumber": 12,
        "hmsId": null,
        "approxOPTime": "04/27/2026 12:00:00",
        "procedures": null,
        "billNumber": "KMN2627OP36879",
        "billDate": "Apr 27 2026 11:01AM",
        "billedDate": "2026-04-27T11:01:14.637",
        "matchWith": null,
        "specialization": null,
        "modeOfBooking": 0,
        "bookingMode": "By Phone",
        "day": 0,
        "month": null,
        "year": 0,
        "smsCount": null,
        "prescribed": null,
        "patientType": "Antenatal;Gynaecology",
        "gender": null,
        "sex": null,
        "address": null,
        "opdDocumentPath": null,
        "documentPath": "",
        "hasVitals": false,
        "admissionId": 3469455,
      },
      {
        "opAppointmentID": 1568870,
        "opAssessmentID": 0,
        "opAssessmentStatus": 0,
        "physicianVisitId": 286753,
        "scheduleId": 8304,
        "patientId": 477445,
        "uhid": 490028,
        "mobileNo": "7200039239",
        "age": "",
        "age1": "27 Years",
        "patientName": "Mrs. SHUBIKSHA.T.V",
        "appointmentDate": "2026-04-27T00:00:00",
        "appointmentStatus": 0,
        "attendedStatus": 2,
        "visitPurpose": 1,
        "isPreBooked": 0,
        "refUId": 10001420,
        "refernceNumber": "R60401568870",
        "remarks": "",
        "attendedTime": "0001-01-01T00:00:00",
        "app_Status": "Walk-In",
        "att_Status": "Check-Out",
        "purposeofVisit": "R",
        "consultantName": null,
        "opTimings": null,
        "createdOn": "2026-04-27T11:56:01.023",
        "createdUser": "Ms.Vidhyabharathi Balakrishnan",
        "modifiedUser": null,
        "referedBy": "Self",
        "rowNumber": 24,
        "hmsId": null,
        "approxOPTime": "04/27/2026 13:50:00",
        "procedures": null,
        "billNumber": "KMN2627OP37037",
        "billDate": "Apr 27 2026 11:41AM",
        "billedDate": "2026-04-27T11:41:40.12",
        "matchWith": null,
        "specialization": null,
        "modeOfBooking": 0,
        "bookingMode": "Walk-In",
        "day": 0,
        "month": null,
        "year": 0,
        "smsCount": null,
        "prescribed": null,
        "patientType": "Antenatal;Gynaecology",
        "gender": null,
        "sex": null,
        "address": null,
        "opdDocumentPath": null,
        "documentPath": "",
        "hasVitals": false,
        "admissionId": 3469597,
      },
      {
        "opAppointmentID": 1568878,
        "opAssessmentID": 0,
        "opAssessmentStatus": 0,
        "physicianVisitId": 286753,
        "scheduleId": 8304,
        "patientId": 572459,
        "uhid": 581250,
        "mobileNo": "9840218813",
        "age": "",
        "age1": "30 Years",
        "patientName": "Mrs. PRAVEENA",
        "appointmentDate": "2026-04-27T00:00:00",
        "appointmentStatus": 0,
        "attendedStatus": 2,
        "visitPurpose": 1,
        "isPreBooked": 0,
        "refUId": 10001466,
        "refernceNumber": "R60401568878",
        "remarks": "",
        "attendedTime": "0001-01-01T00:00:00",
        "app_Status": "Walk-In",
        "att_Status": "Check-Out",
        "purposeofVisit": "R",
        "consultantName": null,
        "opTimings": null,
        "createdOn": "2026-04-27T12:02:02.703",
        "createdUser": "Ms.Vidhyabharathi Balakrishnan",
        "modifiedUser": null,
        "referedBy": "Self",
        "rowNumber": 25,
        "hmsId": null,
        "approxOPTime": "04/27/2026 14:00:00",
        "procedures": null,
        "billNumber": "KMN2627OP36871",
        "billDate": "Apr 27 2026 10:58AM",
        "billedDate": "2026-04-27T10:58:05.787",
        "matchWith": null,
        "specialization": null,
        "modeOfBooking": 0,
        "bookingMode": "Walk-In",
        "day": 0,
        "month": null,
        "year": 0,
        "smsCount": null,
        "prescribed": null,
        "patientType": "Antenatal;Gynaecology",
        "gender": null,
        "sex": null,
        "address": null,
        "opdDocumentPath": null,
        "documentPath": "",
        "hasVitals": false,
        "admissionId": 3469435,
      },
      {
        "opAppointmentID": 1568894,
        "opAssessmentID": 0,
        "opAssessmentStatus": 0,
        "physicianVisitId": 286753,
        "scheduleId": 8304,
        "patientId": 547764,
        "uhid": 557925,
        "mobileNo": "8056407547",
        "age": "",
        "age1": "30 Years",
        "patientName": "Mrs. NIRANJANI.C",
        "appointmentDate": "2026-04-27T00:00:00",
        "appointmentStatus": 0,
        "attendedStatus": 2,
        "visitPurpose": 1,
        "isPreBooked": 0,
        "refUId": 10001561,
        "refernceNumber": "R60401568894",
        "remarks": "",
        "attendedTime": "0001-01-01T00:00:00",
        "app_Status": "Walk-In",
        "att_Status": "Check-Out",
        "purposeofVisit": "R",
        "consultantName": null,
        "opTimings": null,
        "createdOn": "2026-04-27T12:12:45.903",
        "createdUser": "Ms.Vidhyabharathi Balakrishnan",
        "modifiedUser": null,
        "referedBy": "Self",
        "rowNumber": 26,
        "hmsId": null,
        "approxOPTime": "04/27/2026 14:10:00",
        "procedures": null,
        "billNumber": "KMN2627OP37161",
        "billDate": "Apr 27 2026 12:09PM",
        "billedDate": "2026-04-27T12:09:21.627",
        "matchWith": null,
        "specialization": null,
        "modeOfBooking": 0,
        "bookingMode": "Walk-In",
        "day": 0,
        "month": null,
        "year": 0,
        "smsCount": null,
        "prescribed": null,
        "patientType": "Antenatal;Gynaecology",
        "gender": null,
        "sex": null,
        "address": null,
        "opdDocumentPath": null,
        "documentPath": "",
        "hasVitals": false,
        "admissionId": 3469716,
      },
      {
        "opAppointmentID": 1567873,
        "opAssessmentID": 0,
        "opAssessmentStatus": 0,
        "physicianVisitId": 286753,
        "scheduleId": 8304,
        "patientId": 596243,
        "uhid": 604035,
        "mobileNo": "9789482709",
        "age": "",
        "age1": null,
        "patientName": "Mr. RAJESWARI ",
        "appointmentDate": "2026-04-27T11:00:00",
        "appointmentStatus": 0,
        "attendedStatus": 2,
        "visitPurpose": 0,
        "isPreBooked": 1,
        "refUId": 9995320,
        "refernceNumber": "C60401567873",
        "remarks": "c s",
        "attendedTime": "0001-01-01T00:00:00",
        "app_Status": "Fixed",
        "att_Status": "Check-Out",
        "purposeofVisit": "C",
        "consultantName": null,
        "opTimings": null,
        "createdOn": "2026-04-25T11:18:24.04",
        "createdUser": "Ms.Vaina Shri",
        "modifiedUser": null,
        "referedBy": "Self",
        "rowNumber": 5,
        "hmsId": null,
        "approxOPTime": "04/27/2026 10:50:00",
        "procedures": null,
        "billNumber": "KMN2627OP36791",
        "billDate": "Apr 27 2026 10:38AM",
        "billedDate": "2026-04-27T10:38:14.17",
        "matchWith": null,
        "specialization": null,
        "modeOfBooking": 0,
        "bookingMode": "By Phone",
        "day": 0,
        "month": null,
        "year": 0,
        "smsCount": null,
        "prescribed": null,
        "patientType": "Antenatal;Gynaecology",
        "gender": null,
        "sex": null,
        "address": null,
        "opdDocumentPath": null,
        "documentPath": "",
        "hasVitals": false,
        "admissionId": 3469367,
      },
      {
        "opAppointmentID": 1568966,
        "opAssessmentID": 0,
        "opAssessmentStatus": 0,
        "physicianVisitId": 286753,
        "scheduleId": 8304,
        "patientId": 503514,
        "uhid": 515123,
        "mobileNo": "7293871564",
        "age": "",
        "age1": "32 Years",
        "patientName": "Mrs. LAKSHMI PRIYA.L.J",
        "appointmentDate": "2026-04-27T00:00:00",
        "appointmentStatus": 0,
        "attendedStatus": 2,
        "visitPurpose": 1,
        "isPreBooked": 0,
        "refUId": 10001921,
        "refernceNumber": "R60401568966",
        "remarks": "",
        "attendedTime": "0001-01-01T00:00:00",
        "app_Status": "Walk-In",
        "att_Status": "Check-Out",
        "purposeofVisit": "R",
        "consultantName": null,
        "opTimings": null,
        "createdOn": "2026-04-27T12:51:33.69",
        "createdUser": "Ms.Vidhyabharathi Balakrishnan",
        "modifiedUser": null,
        "referedBy": "Self",
        "rowNumber": 27,
        "hmsId": null,
        "approxOPTime": "04/27/2026 14:20:00",
        "procedures": null,
        "billNumber": "KMN2627OP37262",
        "billDate": "Apr 27 2026 12:35PM",
        "billedDate": "2026-04-27T12:35:06.627",
        "matchWith": null,
        "specialization": null,
        "modeOfBooking": 0,
        "bookingMode": "Walk-In",
        "day": 0,
        "month": null,
        "year": 0,
        "smsCount": null,
        "prescribed": null,
        "patientType": "Antenatal;Gynaecology",
        "gender": null,
        "sex": null,
        "address": null,
        "opdDocumentPath": null,
        "documentPath": "",
        "hasVitals": false,
        "admissionId": 3469824,
      },
      {
        "opAppointmentID": 1568997,
        "opAssessmentID": 0,
        "opAssessmentStatus": 0,
        "physicianVisitId": 286753,
        "scheduleId": 8304,
        "patientId": 524659,
        "uhid": 535844,
        "mobileNo": "7301098922",
        "age": "",
        "age1": "35 Years",
        "patientName": "Mrs. PRIYAMBADA SUBUDHI",
        "appointmentDate": "2026-04-27T00:00:00",
        "appointmentStatus": 0,
        "attendedStatus": 2,
        "visitPurpose": 1,
        "isPreBooked": 0,
        "refUId": 10002050,
        "refernceNumber": "R60401568997",
        "remarks": "",
        "attendedTime": "0001-01-01T00:00:00",
        "app_Status": "Walk-In",
        "att_Status": "Check-Out",
        "purposeofVisit": "R",
        "consultantName": null,
        "opTimings": null,
        "createdOn": "2026-04-27T13:06:10.227",
        "createdUser": "Ms.Vidhyabharathi Balakrishnan",
        "modifiedUser": null,
        "referedBy": "Self",
        "rowNumber": 28,
        "hmsId": null,
        "approxOPTime": "04/27/2026 14:30:00",
        "procedures": null,
        "billNumber": "KMN2627OP37320",
        "billDate": "Apr 27 2026 12:53PM",
        "billedDate": "2026-04-27T12:53:23.74",
        "matchWith": null,
        "specialization": null,
        "modeOfBooking": 0,
        "bookingMode": "Walk-In",
        "day": 0,
        "month": null,
        "year": 0,
        "smsCount": null,
        "prescribed": null,
        "patientType": "Antenatal;Gynaecology",
        "gender": null,
        "sex": null,
        "address": null,
        "opdDocumentPath": null,
        "documentPath": "",
        "hasVitals": false,
        "admissionId": 3469871,
      },
      {
        "opAppointmentID": 1568998,
        "opAssessmentID": 0,
        "opAssessmentStatus": 0,
        "physicianVisitId": 286753,
        "scheduleId": 8304,
        "patientId": 563763,
        "uhid": 573206,
        "mobileNo": "9940060291",
        "age": "",
        "age1": "28 Years",
        "patientName": "Mrs. SUBALAKSHMI.A",
        "appointmentDate": "2026-04-27T00:00:00",
        "appointmentStatus": 0,
        "attendedStatus": 2,
        "visitPurpose": 1,
        "isPreBooked": 0,
        "refUId": 10002051,
        "refernceNumber": "R60401568998",
        "remarks": "",
        "attendedTime": "0001-01-01T00:00:00",
        "app_Status": "Walk-In",
        "att_Status": "Check-Out",
        "purposeofVisit": "R",
        "consultantName": null,
        "opTimings": null,
        "createdOn": "2026-04-27T13:06:13.213",
        "createdUser": "Ms.Vidhyabharathi Balakrishnan",
        "modifiedUser": null,
        "referedBy": "Self",
        "rowNumber": 29,
        "hmsId": null,
        "approxOPTime": "04/27/2026 14:40:00",
        "procedures": null,
        "billNumber": "KMN2627OP37347",
        "billDate": "Apr 27 2026  1:00PM",
        "billedDate": "2026-04-27T13:00:19.923",
        "matchWith": null,
        "specialization": null,
        "modeOfBooking": 0,
        "bookingMode": "Walk-In",
        "day": 0,
        "month": null,
        "year": 0,
        "smsCount": null,
        "prescribed": null,
        "patientType": "Antenatal;Gynaecology",
        "gender": null,
        "sex": null,
        "address": null,
        "opdDocumentPath": null,
        "documentPath": "",
        "hasVitals": false,
        "admissionId": 3469906,
      },
      {
        "opAppointmentID": 1569016,
        "opAssessmentID": 0,
        "opAssessmentStatus": 0,
        "physicianVisitId": 286753,
        "scheduleId": 8304,
        "patientId": 585532,
        "uhid": 593684,
        "mobileNo": "9600025950",
        "age": "",
        "age1": "39 Years",
        "patientName": "Mrs. K SASIREKHA",
        "appointmentDate": "2026-04-27T00:00:00",
        "appointmentStatus": 0,
        "attendedStatus": 2,
        "visitPurpose": 0,
        "isPreBooked": 0,
        "refUId": 10002199,
        "refernceNumber": "C60401569016",
        "remarks": "",
        "attendedTime": "0001-01-01T00:00:00",
        "app_Status": "Walk-In",
        "att_Status": "Check-Out",
        "purposeofVisit": "C",
        "consultantName": null,
        "opTimings": null,
        "createdOn": "2026-04-27T13:24:57.227",
        "createdUser": "Ms.Vidhyabharathi Balakrishnan",
        "modifiedUser": null,
        "referedBy": "Self",
        "rowNumber": 30,
        "hmsId": null,
        "approxOPTime": "04/27/2026 14:50:00",
        "procedures": null,
        "billNumber": "KMN2627OP37084",
        "billDate": "Apr 27 2026 11:52AM",
        "billedDate": "2026-04-27T11:52:56",
        "matchWith": null,
        "specialization": null,
        "modeOfBooking": 0,
        "bookingMode": "Walk-In",
        "day": 0,
        "month": null,
        "year": 0,
        "smsCount": null,
        "prescribed": null,
        "patientType": "Antenatal;Gynaecology",
        "gender": null,
        "sex": null,
        "address": null,
        "opdDocumentPath": null,
        "documentPath": "",
        "hasVitals": false,
        "admissionId": 3469651,
      },
    ];
  }

  void _showVitalsDialog(Map<String, dynamic> patient) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext context) {
        return Container(
          height: MediaQuery.of(context).size.height * 0.85,
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              Container(
                margin: const EdgeInsets.only(top: 12),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: primaryPurple.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              Icons.person_rounded,
                              color: primaryPurple,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  patient['patientName']?.toString() ??
                                      'Unknown Patient',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: textPrimary,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 2),
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: primaryPurple.withOpacity(0.1),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        'UHID: ${patient['uhid'] ?? 'N/A'}',
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w600,
                                          color: primaryPurple,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: successGreen.withOpacity(0.1),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        'Bill: ${patient['billNumber'] ?? 'N/A'}',
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w600,
                                          color: successGreen,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, size: 20),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'VITAL',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1,
                          color: textPrimary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _buildDummyVitalField('Temperature', '98.6 °F'),
                      const SizedBox(height: 12),
                      _buildDummyVitalField('Pulse Rate', '72 /min'),
                      const SizedBox(height: 12),
                      _buildDummyVitalField('Respiratory Rate', '16 /min'),
                      const SizedBox(height: 12),
                      _buildDummyVitalField('SPO2', '98 %'),
                      const SizedBox(height: 12),
                      _buildDummyVitalField('Blood Pressure', '120/80 mmHg'),
                      const SizedBox(height: 12),
                      _buildDummyVitalField('Pain Score', '2 /10'),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _buildDummyVitalField(
                              'Height',
                              '170 cm',
                              compact: true,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _buildDummyVitalField(
                              'Weight',
                              '70 kg',
                              compact: true,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: greyBackground,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'BMI',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: textSecondary,
                              ),
                            ),
                            Text(
                              '24.2 kg/m²',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.05),
                      blurRadius: 10,
                      offset: const Offset(0, -5),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Vitals saved (Demo)'),
                              backgroundColor: Colors.green,
                            ),
                          );
                          Navigator.pop(context);
                        },
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          backgroundColor: primaryPurple,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text('Submit'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(context),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          side: BorderSide(color: greyBorder),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Text(
                          'Cancel',
                          style: TextStyle(color: textSecondary),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildDummyVitalField(
    String label,
    String value, {
    bool compact = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.favorite_rounded, size: 14, color: primaryPurple),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: textPrimary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Container(
          height: compact ? 44 : 50,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: greyBackground,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: greyBorder),
          ),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  decoration: InputDecoration(
                    hintText: value,
                    hintStyle: TextStyle(color: textPrimary, fontSize: 13),
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.zero,
                  ),
                  style: TextStyle(fontSize: 13, color: textPrimary),
                  keyboardType: TextInputType.number,
                ),
              ),
              Text(
                label == 'Blood Pressure'
                    ? 'mmHg'
                    : (label.contains('Temperature')
                          ? '°F'
                          : (label.contains('Height')
                                ? 'cm'
                                : (label.contains('Weight') ? 'kg' : ''))),
                style: TextStyle(
                  fontSize: 12,
                  color: textSecondary,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _showPatientDetails(Map<String, dynamic> patient) {
    bool hideBottomButtons = _shouldHideBottomButtons(patient);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return DraggableScrollableSheet(
          initialChildSize: 0.7,
          minChildSize: 0.5,
          maxChildSize: 0.9,
          builder: (context, scrollController) {
            return Container(
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: Column(
                children: [
                  Container(
                    margin: const EdgeInsets.only(top: 12),
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  Expanded(
                    child: ListView(
                      controller: scrollController,
                      padding: const EdgeInsets.all(16),
                      children: [
                        _buildPatientHeaderWithClose(patient),
                        const SizedBox(height: 20),
                        _buildInfoSection('Personal Information', [
                          {
                            'label': 'Age',
                            'value': patient['age1']?.toString() ?? 'N/A',
                          },
                          {
                            'label': 'Gender',
                            'value': patient['gender']?.toString() ?? 'N/A',
                          },
                          {
                            'label': 'Mobile',
                            'value': patient['mobileNo']?.toString() ?? 'N/A',
                          },
                          {
                            'label': 'Address',
                            'value': '123 Test Address, City',
                          },
                        ]),
                        const SizedBox(height: 16),
                        _buildInfoSection('Appointment Details', [
                          {
                            'label': 'Appointment ID',
                            'value':
                                patient['opAppointmentID']?.toString() ?? 'N/A',
                          },
                          {
                            'label': 'Appointment Date',
                            'value':
                                patient['appointmentDate']?.toString() ?? 'N/A',
                          },
                          {
                            'label': 'Time Slot',
                            'value': _extractTimeFromApprox(
                              patient['approxOPTime']?.toString(),
                            ),
                          },
                          {
                            'label': 'Mode',
                            'value':
                                patient['bookingMode']?.toString() ?? 'N/A',
                          },
                          {
                            'label': 'Type',
                            'value': patient['purposeofVisit'] == 'C'
                                ? 'Consultation'
                                : 'Follow-up',
                          },
                        ]),
                        const SizedBox(height: 16),
                        if (!hideBottomButtons) _buildActionButtons(patient),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildPatientHeaderWithClose(Map<String, dynamic> patient) {
    String name = patient['patientName']?.toString() ?? 'Unknown Patient';
    String firstName = _extractFirstName(name);
    String uhid = patient['uhid']?.toString() ?? 'N/A';
    String billNumber = patient['billNumber']?.toString() ?? 'N/A';

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 50,
          height: 50,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [primaryPurple, primaryDarkPurple],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Center(
            child: Text(
              firstName.isNotEmpty ? firstName[0].toUpperCase() : '?',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                name,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: textPrimary,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 4),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: primaryPurple.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      'UHID: $uhid',
                      style: TextStyle(
                        fontSize: 11,
                        color: primaryPurple,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: successGreen.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      'Bill No: $billNumber',
                      style: TextStyle(
                        fontSize: 11,
                        color: successGreen,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        IconButton(
          icon: Icon(Icons.close_rounded, color: textSecondary, size: 20),
          onPressed: () => Navigator.pop(context),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(),
        ),
      ],
    );
  }

  Widget _buildInfoSection(String title, List<Map<String, String>> items) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.info_outline, size: 16, color: primaryPurple),
            const SizedBox(width: 8),
            Text(
              title,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: textPrimary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: greyBackground,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            children: items.map((item) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    SizedBox(
                      width: 100,
                      child: Text(
                        item['label']!,
                        style: TextStyle(fontSize: 12, color: textSecondary),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        item['value']!,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: textPrimary,
                        ),
                        textAlign: TextAlign.right,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  Widget _buildActionButtons(Map<String, dynamic> patient) {
    return Row(
      children: [
        Expanded(
          child: ElevatedButton.icon(
            onPressed: () => _showVitalsDialog(patient),
            icon: const Icon(Icons.monitor_heart, size: 18),
            label: const Text('Vital'),
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryPurple,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              textStyle: const TextStyle(fontSize: 13),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _refreshPatients() async {
    setState(() {
      _isRefreshing = true;
    });

    await Future.delayed(const Duration(seconds: 1));
    _loadDummyData();

    setState(() {
      _isRefreshing = false;
    });

    _animationController.reset();
    _animationController.forward();
    _headerAnimationController.reset();
    _headerAnimationController.forward();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final bool isTablet = size.width > 600;

    return Scaffold(
      backgroundColor: backgroundLight,
      appBar: _buildAppBar(isTablet),
      body: SafeArea(
        child: NotificationListener<ScrollNotification>(
          onNotification: (scrollInfo) {
            if (scrollInfo is ScrollUpdateNotification) {
              _onScroll();
            }
            return false;
          },
          child: GestureDetector(
            onTap: () {
              FocusScope.of(context).unfocus();
            },
            child: FadeTransition(
              opacity: _animationController,
              child: Column(
                children: [
                  Expanded(
                    child: _isLoading
                        ? _buildShimmerLoading()
                        : _dummyPatients.isEmpty
                        ? _buildEmptyState(
                            'No patients found',
                            Icons.info_outline_rounded,
                          )
                        : Scrollbar(
                            controller: _scrollController,
                            thumbVisibility: true,
                            thickness: 6,
                            radius: const Radius.circular(10),
                            child: CustomScrollView(
                              controller: _scrollController,
                               keyboardDismissBehavior:
                                  ScrollViewKeyboardDismissBehavior.manual, 
                              physics: const BouncingScrollPhysics(
                                parent: AlwaysScrollableScrollPhysics(),
                              ),
                              slivers: [
                                SliverPadding(
                                  padding: const EdgeInsets.fromLTRB(
                                    16,
                                    0,
                                    16,
                                    100,
                                  ),
                                  sliver: SliverList(
                                    delegate: SliverChildBuilderDelegate((
                                      context,
                                      index,
                                    ) {
                                      final patient = filteredPatients[index];

                                      return TweenAnimationBuilder<double>(
                                        duration: Duration(
                                          milliseconds: 400 + (index * 50),
                                        ),
                                        curve: Curves.easeOutCubic,
                                        tween: Tween(begin: 0.0, end: 1.0),
                                        builder: (context, value, child) {
                                          return Transform.translate(
                                            offset: Offset(0, 30 * (1 - value)),
                                            child: Opacity(
                                              opacity: value,
                                              child: Container(
                                                margin: const EdgeInsets.only(
                                                  bottom: 12,
                                                ),
                                                child: child,
                                              ),
                                            ),
                                          );
                                        },
                                        child: _buildPatientCardWithNewLogic(
                                          patient,
                                        ),
                                      );
                                    }, childCount: filteredPatients.length),
                                  ),
                                ),
                              ],
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      bottomSheet: _buildBottomSearchBar(size),
    );
  }

  Widget _buildShimmerLoading() {
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: 5,
      itemBuilder: (context, index) {
        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.02),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 45,
                    height: 45,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade200,
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: double.infinity,
                          height: 14,
                          decoration: BoxDecoration(
                            color: Colors.grey.shade200,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Container(
                          width: 80,
                          height: 12,
                          decoration: BoxDecoration(
                            color: Colors.grey.shade200,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                height: 40,
                decoration: BoxDecoration(
                  color: Colors.grey.shade200,
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                height: 40,
                decoration: BoxDecoration(
                  color: Colors.grey.shade200,
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Container(
                      height: 36,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade200,
                        borderRadius: BorderRadius.circular(25),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Container(
                      height: 36,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade200,
                        borderRadius: BorderRadius.circular(25),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildBottomSearchBar(Size size) {
    return Container(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom > 0
            ? 0
            : MediaQuery.of(context).padding.bottom,
      ),
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14),
            child: Container(
              height: 48,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.92),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: _searchFocusNode.hasFocus
                      ? primaryPurple.withOpacity(0.35)
                      : primaryPurple.withOpacity(0.15),
                  width: 1.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.04),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                  if (_searchFocusNode.hasFocus)
                    BoxShadow(
                      color: primaryPurple.withOpacity(0.15),
                      blurRadius: 12,
                      spreadRadius: 1,
                    ),
                ],
              ),
              child: Row(
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    child: Icon(
                      Icons.search_rounded,
                      color: _searchFocusNode.hasFocus
                          ? primaryPurple
                          : Colors.grey.shade600,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      focusNode: _searchFocusNode,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: textPrimary,
                        letterSpacing: 0.2,
                      ),
                      cursorColor: primaryPurple,
                      decoration: InputDecoration(
                        isDense: true,
                        hintText: 'Search patients, UHID, mobile...',
                        hintStyle: TextStyle(
                          fontSize: 13,
                          color: Colors.grey.shade500,
                          fontWeight: FontWeight.w500,
                        ),
                        border: InputBorder.none,
                      ),
                    ),
                  ),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 250),
                    transitionBuilder: (child, animation) {
                      return ScaleTransition(scale: animation, child: child);
                    },
                    child: _searchController.text.isNotEmpty
                        ? GestureDetector(
                            key: const ValueKey('clear'),
                            onTap: () {
                              _searchController.clear();
                              setState(() {
                                _searchQuery = '';
                              });
                              FocusScope.of(context).unfocus();
                            },
                            child: Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: primaryPurple.withOpacity(0.1),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.close_rounded,
                                size: 16,
                                color: primaryPurple,
                              ),
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar(bool isTablet) {
    String formattedDateTime = '';
    String slotTime = '';

    if (widget.date.isNotEmpty && widget.time.isNotEmpty) {
      try {
        DateTime parsedDate = DateFormat('dd-MM-yyyy').parse(widget.date);
        String formattedDate = DateFormat('dd-MMM').format(parsedDate);

        if (widget.time.contains('-')) {
          slotTime = widget.time;
        } else {
          slotTime = widget.time;
        }

        formattedDateTime = '$formattedDate | $slotTime';
      } catch (e) {
        formattedDateTime = '${widget.date} | ${widget.time}';
      }
    } else if (widget.date.isNotEmpty) {
      formattedDateTime = widget.date;
    } else if (widget.time.isNotEmpty) {
      formattedDateTime = widget.time;
    }

    return PreferredSize(
      preferredSize: Size.fromHeight(_appBarHeight),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
        height: _appBarHeight,
        child: Material(
          elevation: _isScrolled ? 4 : 0,
          shadowColor: _isScrolled
              ? Colors.black.withOpacity(0.1)
              : Colors.transparent,
          child: Container(
            color: Colors.white,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade50,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          Icons.arrow_back_ios_new_rounded,
                          color: textPrimary,
                          size: 18,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 3,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            widget.doctorName,
                            style: TextStyle(
                              color: textPrimary,
                              fontSize: _isScrolled ? 15 : 17,
                              fontWeight: FontWeight.w700,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (!_isScrolled) ...[
                            const SizedBox(height: 1),
                            Text(
                              widget.specialization,
                              style: TextStyle(
                                color: textSecondary,
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 1),
                            Text(
                              formattedDateTime,
                              style: TextStyle(
                                color: textLight,
                                fontSize: 10,
                                fontWeight: FontWeight.w500,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ],
                      ),
                    ),
                    Container(
                      margin: const EdgeInsets.only(right: 12),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: primaryPurple.withOpacity(0.2),
                        ),
                        boxShadow: const [
                          BoxShadow(
                            color: Colors.black12,
                            blurRadius: 8,
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.person_outline_rounded,
                            size: 14,
                            color: primaryPurple,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '$totalPatients',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: textPrimary,
                            ),
                          ),
                        ],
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
  }

  Widget _buildEmptyState(String message, IconData icon) {
    return Center(
      child: TweenAnimationBuilder<double>(
        duration: const Duration(milliseconds: 800),
        tween: Tween(begin: 0.0, end: 1.0),
        curve: Curves.elasticOut,
        builder: (context, value, child) {
          return Transform.scale(
            scale: value,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.grey.shade100,
                  ),
                  child: Icon(icon, size: 48, color: Colors.grey.shade400),
                ),
                const SizedBox(height: 16),
                Text(
                  message,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: textPrimary,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
