import 'dart:async';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

//==================================================================================================
//==================================================================================================
//==================================================================================================
//==================================================================================================
//==================================================================================================
//==================================================================================================

class PatientButtonConfig {
  final Map<String, dynamic>? mainButton;
  final List<Map<String, dynamic>> swipeActions;

  PatientButtonConfig({required this.mainButton, required this.swipeActions});
}

// ---------- Main Widget ----------
class PatientListPage3 extends StatefulWidget {
  final String doctorName;
  final String specialization;
  final String date;
  final String time;
  final List<Map<String, dynamic>> patients;
  final String appointmentId;
  final String physicianVisitId;

  const PatientListPage3({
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
  State<PatientListPage3> createState() => _PatientListPageState();
}

// ---------- State Class ----------
class _PatientListPageState extends State<PatientListPage3>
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

  // Scroll animation for AppBar
  double _appBarOpacity = 1.0;
  double _appBarHeight = 90;
  bool _isScrolled = false;

  // Dummy data variables
  bool _isLoading = true;

  // Track which patient card is currently slid open
  String? _openCardId;

  // Color scheme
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

  List<Map<String, dynamic>> get filteredPatients {
    if (_dummyPatients.isEmpty) return [];

    if (_searchQuery.isEmpty && _selectedFilter == 'All') return _dummyPatients;

    return _dummyPatients.where((patient) {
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

    // Load dummy data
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

  // ---------- Helper Methods ----------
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

  String _getAttStatusFromInt(int? status) {
    switch (status) {
      case -1:
        return 'Not Visited';
      case 0:
        return 'Arrived';
      case 1:
        return 'Check-In';
      case 2:
        return 'Check-Out';
      case 6:
        return 'Pause';
      default:
        return 'Not Visited';
    }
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

  // ---------- Button Configuration Logic ----------
  PatientButtonConfig _getButtonConfig(Map<String, dynamic> patient) {
    // Get the attendedStatus numeric value and att_Status string value
    int attendedStatus = patient['attendedStatus'] ?? -1;
    String attStatus = patient['att_Status']?.toString() ?? 'Not Visited';

    String billNumber = patient['billNumber']?.toString() ?? '';

    Map<String, dynamic>? mainButton;
    List<Map<String, dynamic>> swipeActions = [];

    // CHECK FOR NO SHOW STATUS - Show Arrived and Not Visited buttons
    if (attStatus.toLowerCase() == 'no show') {
      mainButton = {
        'label': 'No Show',
        'icon': Icons.person_off_rounded,
        'color': Colors.red.shade400,
        'isBadge': true,
      };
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

    // CHECK FOR NOT VISITED (No bill)
    if (attStatus.toLowerCase() == 'not visited' &&
        (billNumber.isEmpty || billNumber == 'null')) {
      mainButton = {
        'label': 'Not Visited',
        'icon': Icons.person_off_rounded,
        'color': textSecondary,
        'isBadge': true,
      };
      // No swipe actions - only vitals button will show
      return PatientButtonConfig(
        mainButton: mainButton,
        swipeActions: swipeActions,
      );
    }

    // CHECK FOR CHECK-OUT (attendedStatus = 2)
    if (attendedStatus == 2 || attStatus.toLowerCase() == 'check-out') {
      mainButton = {
        'label': 'No Action',
        'icon': Icons.check_circle_outline,
        'color': successGreen,
        'isBadge': false,
      };
      // No swipe actions for check-out
      return PatientButtonConfig(
        mainButton: mainButton,
        swipeActions: swipeActions,
      );
    }

    // Normal switch case based on attendedStatus numeric value
    switch (attendedStatus) {
      case -1: // Not Visited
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

  // Check if bottom action buttons should be hidden
  bool _shouldHideBottomButtons(Map<String, dynamic> patient) {
    int attendedStatus = patient['attendedStatus'] ?? -1;
    String attStatus = patient['att_Status']?.toString() ?? '';
    String billNumber = patient['billNumber']?.toString() ?? '';

    // Hide for Check-Out
    if (attendedStatus == 2 || attStatus.toLowerCase() == 'check-out') {
      return true;
    }

    // Hide for Not Visited (no bill)
    if (attStatus.toLowerCase() == 'not visited' &&
        (billNumber.isEmpty || billNumber == 'null')) {
      return true;
    }

    return false;
  }

  // ---------- Card Building ----------
  Widget _buildPatientCardWithNewLogic(Map<String, dynamic> patient) {
    final config = _getButtonConfig(patient);
    int attendedStatus = patient['attendedStatus'] ?? -1;
    String attStatus = patient['att_Status']?.toString() ?? '';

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
    String firstName =
        patient['firstName']?.toString() ?? _extractFirstName(name);
    String uhid = patient['uhid']?.toString() ?? '';
    String age1 = patient['age1']?.toString() ?? '0 Years';
    String gender = patient['gender']?.toString() ?? 'Male';
    String genderShort = gender.isNotEmpty ? gender[0].toUpperCase() : ' ';
    String billNumber = patient['billNumber']?.toString() ?? '0';
    String bookingMode = patient['bookingMode']?.toString() ?? 'Walk-In';
    String purposeofVisit = patient['purposeofVisit']?.toString() ?? 'C';

    // Use att_Status directly from the data instead of converting from numeric
    String attStatusDisplay =
        patient['att_Status']?.toString() ?? 'Not Visited';

    bool isNewPatient = uhid.isEmpty || uhid == '0' || uhid == 'null';
    String opTimings = patient['opTimings']?.toString() ?? '';
    String displayTimeSlot = opTimings.isNotEmpty
        ? opTimings
        : _extractTimeFromApprox(patient['approxOPTime']?.toString());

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
                                fontSize: 11,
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
                                  ? 'Bill: $billNumber'
                                  : 'No Bill',
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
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
                              bookingMode,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: bookingMode == 'Appointment'
                                    ? infoBlue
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
              // Only show bottom buttons if NOT hidden (Check-Out or Not Visited)
              if (!hideBottomButtons) ...[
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

                    // Show action buttons from swipeActions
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
                    ] else ...[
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

  // Get color based on att_Status string value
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
        return textSecondary;
      case 'no show':
        return Colors.red.shade400;
      default:
        return textSecondary;
    }
  }

  // New method to get color based on numeric attendedStatus
  Color _getStatusColorByNumeric(int status) {
    switch (status) {
      case 0: // Arrived
        return infoBlue;
      case 1: // Check-In
        return successGreen;
      case 2: // Check-Out
        return successGreen;
      case 6: // Pause
        return warningOrange;
      case -1: // Not Visited
        return textSecondary;
      default:
        return textSecondary;
    }
  }

  // Keep old method for backward compatibility if needed
  Color _getStatusColor(String status) {
    switch (status.toLowerCase().trim()) {
      case 'arrived':
        return infoBlue;
      case 'check-in':
      case 'checked-in':
        return successGreen;
      case 'check-out':
      case 'checked-out':
        return successGreen;
      case 'pause':
      case 'paused':
        return warningOrange;
      case 'not visited':
        return textSecondary;
      case 'no show':
        return Colors.red.shade400;
      default:
        return textSecondary;
    }
  }

  Widget _buildMainButton(
    Map<String, dynamic> patient,
    Map<String, dynamic>? buttonConfig,
  ) {
    if (buttonConfig == null) {
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: textSecondary.withOpacity(0.1),
          borderRadius: BorderRadius.circular(25),
          border: Border.all(color: textSecondary.withOpacity(0.3)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.person_off_rounded, color: textSecondary, size: 16),
            const SizedBox(width: 6),
            Text(
              'Not Visited',
              style: TextStyle(
                color: textSecondary,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );
    }

    final bool isBadge = buttonConfig['isBadge'] == true;
    final String label = buttonConfig['label'];
    final IconData icon = buttonConfig['icon'];
    final Color color = buttonConfig['color'];

    return Container(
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

  // ---------- Action Handlers ----------
  void _handleButtonAction(
    Map<String, dynamic> patient,
    String actionLabel, {
    bool showDialog = false,
  }) {
    if (actionLabel == 'No Action') {
      // Do nothing for No Action button
      return;
    }

    if (actionLabel == 'Check-Out' || showDialog) {
      _showCheckOutConfirmation(patient, actionLabel);
      return;
    }

    // Show confirmation dialog for Check-In, Pause, and Arrived
    if (actionLabel == 'Check-In' ||
        actionLabel == 'Pause' ||
        actionLabel == 'Arrived' ||
        actionLabel == 'Not Visited') {
      _showStatusConfirmationDialog(patient, actionLabel);
      return;
    }

    // For other actions, update directly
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
      builder: (BuildContext context) {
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
                          Navigator.pop(context); // Just close the dialog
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
                          Navigator.pop(context); // Close dialog
                          // Update the status
                          _updatePatientStatus(patient, actionLabel);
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
        case 'No Show':
          patient['attendedStatus'] = -1;
          patient['att_Status'] = 'No Show';
          break;
      }
    });

    if (mounted) {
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
      builder: (BuildContext context) {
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
                          onPressed: () => Navigator.pop(context),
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
                            Navigator.pop(context);
                            setState(() {
                              // Set to Check-Out (attendedStatus = 2)
                              patient['attendedStatus'] = 2;
                              patient['att_Status'] = actionLabel;
                            });

                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    '${patient['patientName']} marked as $actionLabel',
                                  ),
                                  backgroundColor: primaryPurple,
                                  behavior: SnackBarBehavior.floating,
                                  duration: const Duration(seconds: 2),
                                ),
                              );
                            }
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
                            Navigator.pop(context);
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

  // ---------- Dummy Data ----------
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
        "opAppointmentID": 1570808,
        "opAssessmentID": 0,
        "opAssessmentStatus": 0,
        "physicianVisitId": 287675,
        "scheduleId": 4502,
        "patientId": 500848,
        "uhid": 512533,
        "mobileNo": "9894242286",
        "age": "",
        "age1": "41 Years",
        "patientName": "Mr. BALASUBRAMANIAN.R",
        "appointmentDate": "2026-04-30T10:50:00",
        "appointmentStatus": 0,
        "attendedStatus": 6,
        "visitPurpose": 0,
        "isPreBooked": 1,
        "refUId": 10012963,
        "refernceNumber": "C60401570808",
        "remarks": "c",
        "attendedTime": "0001-01-01T00:00:00",
        "app_Status": "Fixed",
        "att_Status": "Paused",
        "purposeofVisit": "R",
        "consultantName": null,
        "opTimings": null,
        "createdOn": "2026-04-30T10:04:17.5",
        "createdUser": "Ms.sangeetha",
        "modifiedUser": null,
        "referedBy": "Self",
        "rowNumber": 12,
        "hmsId": null,
        "approxOPTime": "04/30/2026 10:40:00",
        "procedures": null,
        "billNumber": "KMN2627OP41628",
        "billDate": "Apr 30 2026 11:08AM",
        "billedDate": "2026-04-30T11:08:21.963",
        "matchWith": null,
        "specialization": null,
        "modeOfBooking": 0,
        "bookingMode": "By Phone",
        "day": 0,
        "month": null,
        "year": 0,
        "smsCount": null,
        "prescribed": null,
        "patientType": null,
        "gender": null,
        "sex": null,
        "address": null,
        "opdDocumentPath": null,
        "documentPath": "",
        "hasVitals": false,
        "admissionId": 3473733,
      },
      {
        "opAppointmentID": 0,
        "opAssessmentID": 0,
        "opAssessmentStatus": 0,
        "physicianVisitId": 287675,
        "scheduleId": 4502,
        "patientId": 596526,
        "uhid": 604315,
        "mobileNo": "9444752496",
        "age": "",
        "age1": null,
        "patientName": "Mr. VIJAYABASKAR.AK",
        "appointmentDate": "2026-04-30T09:52:03.723",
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
        "purposeofVisit": "C",
        "consultantName": null,
        "opTimings": null,
        "createdOn": "2026-04-30T09:52:03.723",
        "createdUser": "",
        "modifiedUser": "",
        "referedBy": "",
        "rowNumber": 8,
        "hmsId": null,
        "approxOPTime": "04/30/2026 08:00:00",
        "procedures": null,
        "billNumber": "KMN2627OP41462",
        "billDate": "Apr 30 2026  9:52AM",
        "billedDate": "2026-04-30T09:52:03.723",
        "matchWith": null,
        "specialization": null,
        "modeOfBooking": 0,
        "bookingMode": "",
        "day": 0,
        "month": null,
        "year": 0,
        "smsCount": null,
        "prescribed": null,
        "patientType": null,
        "gender": null,
        "sex": null,
        "address": null,
        "opdDocumentPath": null,
        "documentPath": "",
        "hasVitals": false,
        "admissionId": 3473575,
      },
      {
        "opAppointmentID": 0,
        "opAssessmentID": 0,
        "opAssessmentStatus": 0,
        "physicianVisitId": 287675,
        "scheduleId": 4502,
        "patientId": 551839,
        "uhid": 561769,
        "mobileNo": "9940212476",
        "age": "",
        "age1": "75 Years",
        "patientName": "Mrs. NAGALAKSHMI.B",
        "appointmentDate": "2026-04-30T11:16:10.99",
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
        "purposeofVisit": "C",
        "consultantName": null,
        "opTimings": null,
        "createdOn": "2026-04-30T11:16:10.99",
        "createdUser": "",
        "modifiedUser": "",
        "referedBy": "",
        "rowNumber": 14,
        "hmsId": null,
        "approxOPTime": "04/30/2026 08:10:00",
        "procedures": null,
        "billNumber": "KMN2627OP41647",
        "billDate": "Apr 30 2026 11:16AM",
        "billedDate": "2026-04-30T11:16:10.99",
        "matchWith": null,
        "specialization": null,
        "modeOfBooking": 0,
        "bookingMode": "",
        "day": 0,
        "month": null,
        "year": 0,
        "smsCount": null,
        "prescribed": null,
        "patientType": null,
        "gender": null,
        "sex": null,
        "address": null,
        "opdDocumentPath": null,
        "documentPath": "",
        "hasVitals": false,
        "admissionId": 3473752,
      },
      {
        "opAppointmentID": 1570780,
        "opAssessmentID": 0,
        "opAssessmentStatus": 0,
        "physicianVisitId": 287675,
        "scheduleId": 4502,
        "patientId": 163441,
        "uhid": 179682,
        "mobileNo": "7358486835",
        "age": "",
        "age1": "39 Years",
        "patientName": "Mr. BALAMURUGAN.C",
        "appointmentDate": "2026-04-30T09:40:00",
        "appointmentStatus": 0,
        "attendedStatus": 0,
        "visitPurpose": 0,
        "isPreBooked": 1,
        "refUId": 10012831,
        "refernceNumber": "C60401570780",
        "remarks": "c",
        "attendedTime": "0001-01-01T00:00:00",
        "app_Status": "Fixed",
        "att_Status": "Visited",
        "purposeofVisit": "C",
        "consultantName": null,
        "opTimings": null,
        "createdOn": "2026-04-30T09:33:10.067",
        "createdUser": "Ms.sangeetha",
        "modifiedUser": null,
        "referedBy": "Self",
        "rowNumber": 7,
        "hmsId": null,
        "approxOPTime": "04/30/2026 10:00:00",
        "procedures": null,
        "billNumber": "KMN2627OP41658",
        "billDate": "Apr 30 2026 11:20AM",
        "billedDate": "2026-04-30T11:20:11.597",
        "matchWith": null,
        "specialization": null,
        "modeOfBooking": 0,
        "bookingMode": "By Phone",
        "day": 0,
        "month": null,
        "year": 0,
        "smsCount": null,
        "prescribed": null,
        "patientType": null,
        "gender": null,
        "sex": null,
        "address": null,
        "opdDocumentPath": null,
        "documentPath": "",
        "hasVitals": false,
        "admissionId": 3473762,
      },
      {
        "opAppointmentID": 1570419,
        "opAssessmentID": 0,
        "opAssessmentStatus": 0,
        "physicianVisitId": 287675,
        "scheduleId": 4502,
        "patientId": 171737,
        "uhid": 187926,
        "mobileNo": "9940444109",
        "age": "",
        "age1": "56 Years",
        "patientName": "Mrs. UMARANI E",
        "appointmentDate": "2026-04-30T10:00:00",
        "appointmentStatus": 0,
        "attendedStatus": 0,
        "visitPurpose": 0,
        "isPreBooked": 1,
        "refUId": 10010850,
        "refernceNumber": "C60401570419",
        "remarks": "c",
        "attendedTime": "0001-01-01T00:00:00",
        "app_Status": "Fixed",
        "att_Status": "Visited",
        "purposeofVisit": "C",
        "consultantName": null,
        "opTimings": null,
        "createdOn": "2026-04-29T14:17:58.687",
        "createdUser": "Ms.Elesabethrani Neppolian",
        "modifiedUser": null,
        "referedBy": "Self",
        "rowNumber": 3,
        "hmsId": null,
        "approxOPTime": "04/30/2026 09:20:00",
        "procedures": null,
        "billNumber": "KMN2627OP41667",
        "billDate": "Apr 30 2026 11:23AM",
        "billedDate": "2026-04-30T11:23:42.647",
        "matchWith": null,
        "specialization": null,
        "modeOfBooking": 0,
        "bookingMode": "By Phone",
        "day": 0,
        "month": null,
        "year": 0,
        "smsCount": null,
        "prescribed": null,
        "patientType": null,
        "gender": null,
        "sex": null,
        "address": null,
        "opdDocumentPath": null,
        "documentPath": "",
        "hasVitals": false,
        "admissionId": 3473771,
      },
      {
        "opAppointmentID": 0,
        "opAssessmentID": 0,
        "opAssessmentStatus": 0,
        "physicianVisitId": 287675,
        "scheduleId": 4502,
        "patientId": 358074,
        "uhid": 372925,
        "mobileNo": "9840630687",
        "age": "",
        "age1": "56 Years",
        "patientName": "Mrs. JWALAMALINI.T",
        "appointmentDate": "2026-04-30T11:27:06.417",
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
        "purposeofVisit": "C",
        "consultantName": null,
        "opTimings": null,
        "createdOn": "2026-04-30T11:27:06.417",
        "createdUser": "",
        "modifiedUser": "",
        "referedBy": "",
        "rowNumber": 15,
        "hmsId": null,
        "approxOPTime": "04/30/2026 08:20:00",
        "procedures": null,
        "billNumber": "KMN2627OP41673",
        "billDate": "Apr 30 2026 11:27AM",
        "billedDate": "2026-04-30T11:27:06.417",
        "matchWith": null,
        "specialization": null,
        "modeOfBooking": 0,
        "bookingMode": "",
        "day": 0,
        "month": null,
        "year": 0,
        "smsCount": null,
        "prescribed": null,
        "patientType": null,
        "gender": null,
        "sex": null,
        "address": null,
        "opdDocumentPath": null,
        "documentPath": "",
        "hasVitals": false,
        "admissionId": 3473779,
      },
      {
        "opAppointmentID": 0,
        "opAssessmentID": 0,
        "opAssessmentStatus": 0,
        "physicianVisitId": 287675,
        "scheduleId": 4502,
        "patientId": 12147,
        "uhid": 72298,
        "mobileNo": "9444874059",
        "age": "",
        "age1": "15 Years",
        "patientName": "Master. ARAVIND SHIVA.BS",
        "appointmentDate": "2026-04-30T11:34:22.243",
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
        "purposeofVisit": "C",
        "consultantName": null,
        "opTimings": null,
        "createdOn": "2026-04-30T11:34:22.243",
        "createdUser": "",
        "modifiedUser": "",
        "referedBy": "",
        "rowNumber": 16,
        "hmsId": null,
        "approxOPTime": "04/30/2026 08:30:00",
        "procedures": null,
        "billNumber": "KMN2627OP41694",
        "billDate": "Apr 30 2026 11:34AM",
        "billedDate": "2026-04-30T11:34:22.243",
        "matchWith": null,
        "specialization": null,
        "modeOfBooking": 0,
        "bookingMode": "",
        "day": 0,
        "month": null,
        "year": 0,
        "smsCount": null,
        "prescribed": null,
        "patientType": null,
        "gender": null,
        "sex": null,
        "address": null,
        "opdDocumentPath": null,
        "documentPath": "",
        "hasVitals": false,
        "admissionId": 3473785,
      },
      {
        "opAppointmentID": 0,
        "opAssessmentID": 0,
        "opAssessmentStatus": 0,
        "physicianVisitId": 287675,
        "scheduleId": 4502,
        "patientId": 596677,
        "uhid": 604466,
        "mobileNo": "9444974971",
        "age": "",
        "age1": null,
        "patientName": "Mr. KANNAN R",
        "appointmentDate": "2026-04-30T11:46:15.74",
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
        "purposeofVisit": "C",
        "consultantName": null,
        "opTimings": null,
        "createdOn": "2026-04-30T11:46:15.74",
        "createdUser": "",
        "modifiedUser": "",
        "referedBy": "",
        "rowNumber": 17,
        "hmsId": null,
        "approxOPTime": "04/30/2026 08:40:00",
        "procedures": null,
        "billNumber": "KMN2627OP41734",
        "billDate": "Apr 30 2026 11:46AM",
        "billedDate": "2026-04-30T11:46:15.74",
        "matchWith": null,
        "specialization": null,
        "modeOfBooking": 0,
        "bookingMode": "",
        "day": 0,
        "month": null,
        "year": 0,
        "smsCount": null,
        "prescribed": null,
        "patientType": null,
        "gender": null,
        "sex": null,
        "address": null,
        "opdDocumentPath": null,
        "documentPath": "",
        "hasVitals": false,
        "admissionId": 3473826,
      },
      {
        "opAppointmentID": 1570870,
        "opAssessmentID": 0,
        "opAssessmentStatus": 0,
        "physicianVisitId": 287675,
        "scheduleId": 4502,
        "patientId": 303576,
        "uhid": 318587,
        "mobileNo": "9962976204",
        "age": "",
        "age1": "41 Years",
        "patientName": "Mr. SIVAPRAKASH.S.",
        "appointmentDate": "2026-04-30T12:00:00",
        "appointmentStatus": 0,
        "attendedStatus": 0,
        "visitPurpose": 0,
        "isPreBooked": 1,
        "refUId": 10013316,
        "refernceNumber": "C60401570870",
        "remarks": "c",
        "attendedTime": "0001-01-01T00:00:00",
        "app_Status": "Fixed",
        "att_Status": "Visited",
        "purposeofVisit": "C",
        "consultantName": null,
        "opTimings": null,
        "createdOn": "2026-04-30T11:15:41.127",
        "createdUser": "Ms.Stephi A",
        "modifiedUser": null,
        "referedBy": "",
        "rowNumber": 13,
        "hmsId": null,
        "approxOPTime": "04/30/2026 10:50:00",
        "procedures": null,
        "billNumber": "KMN2627OP41744",
        "billDate": "Apr 30 2026 11:51AM",
        "billedDate": "2026-04-30T11:51:15.583",
        "matchWith": null,
        "specialization": null,
        "modeOfBooking": 0,
        "bookingMode": "By Phone",
        "day": 0,
        "month": null,
        "year": 0,
        "smsCount": null,
        "prescribed": null,
        "patientType": null,
        "gender": null,
        "sex": null,
        "address": null,
        "opdDocumentPath": null,
        "documentPath": "",
        "hasVitals": false,
        "admissionId": 3473853,
      },
      {
        "opAppointmentID": 0,
        "opAssessmentID": 0,
        "opAssessmentStatus": 0,
        "physicianVisitId": 287675,
        "scheduleId": 4502,
        "patientId": 545508,
        "uhid": 555763,
        "mobileNo": "9150123684",
        "age": "",
        "age1": "80 Years",
        "patientName": "Mrs. KOKILA.S",
        "appointmentDate": "2026-04-30T11:56:29.87",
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
        "purposeofVisit": "C",
        "consultantName": null,
        "opTimings": null,
        "createdOn": "2026-04-30T11:56:29.87",
        "createdUser": "",
        "modifiedUser": "",
        "referedBy": "",
        "rowNumber": 20,
        "hmsId": null,
        "approxOPTime": "04/30/2026 08:50:00",
        "procedures": null,
        "billNumber": "KMN2627OP41763",
        "billDate": "Apr 30 2026 11:56AM",
        "billedDate": "2026-04-30T11:56:29.87",
        "matchWith": null,
        "specialization": null,
        "modeOfBooking": 0,
        "bookingMode": "",
        "day": 0,
        "month": null,
        "year": 0,
        "smsCount": null,
        "prescribed": null,
        "patientType": null,
        "gender": null,
        "sex": null,
        "address": null,
        "opdDocumentPath": null,
        "documentPath": "",
        "hasVitals": false,
        "admissionId": 3473858,
      },
      {
        "opAppointmentID": 1570241,
        "opAssessmentID": 0,
        "opAssessmentStatus": 0,
        "physicianVisitId": 287675,
        "scheduleId": 4502,
        "patientId": 15426,
        "uhid": 129575,
        "mobileNo": "9894561292",
        "age": "",
        "age1": "36 Years",
        "patientName": "Mr.GUNASEKAR.A",
        "appointmentDate": "2026-04-30T08:00:00",
        "appointmentStatus": 0,
        "attendedStatus": 0,
        "visitPurpose": 0,
        "isPreBooked": 1,
        "refUId": 10009654,
        "refernceNumber": "C60401570241",
        "remarks": "c",
        "attendedTime": "0001-01-01T00:00:00",
        "app_Status": "Fixed",
        "att_Status": "No Show",
        "purposeofVisit": "C",
        "consultantName": null,
        "opTimings": null,
        "createdOn": "2026-04-29T11:17:26.597",
        "createdUser": "Ms.Keerthana Sivakumar",
        "modifiedUser": null,
        "referedBy": "Self",
        "rowNumber": 1,
        "hmsId": null,
        "approxOPTime": "04/30/2026 09:00:00",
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
        "patientType": null,
        "gender": null,
        "sex": null,
        "address": null,
        "opdDocumentPath": null,
        "documentPath": "",
        "hasVitals": false,
        "admissionId": 0,
      },
      {
        "opAppointmentID": 1570727,
        "opAssessmentID": 0,
        "opAssessmentStatus": 0,
        "physicianVisitId": 287675,
        "scheduleId": 4502,
        "patientId": 445703,
        "uhid": 459574,
        "mobileNo": "9443558772",
        "age": "",
        "age1": "74 Years",
        "patientName": "Mr.SUKUMAR G",
        "appointmentDate": "2026-04-30T10:30:00",
        "appointmentStatus": 0,
        "attendedStatus": 0,
        "visitPurpose": 0,
        "isPreBooked": 1,
        "refUId": 10012630,
        "refernceNumber": "C60401570727",
        "remarks": "c",
        "attendedTime": "0001-01-01T00:00:00",
        "app_Status": "Fixed",
        "att_Status": "No Show",
        "purposeofVisit": "C",
        "consultantName": null,
        "opTimings": null,
        "createdOn": "2026-04-30T07:48:09.627",
        "createdUser": "Ms.Divya M",
        "modifiedUser": null,
        "referedBy": "Self",
        "rowNumber": 4,
        "hmsId": null,
        "approxOPTime": "04/30/2026 09:30:00",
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
        "patientType": null,
        "gender": null,
        "sex": null,
        "address": null,
        "opdDocumentPath": null,
        "documentPath": "",
        "hasVitals": false,
        "admissionId": 0,
      },
      {
        "opAppointmentID": 1570729,
        "opAssessmentID": 0,
        "opAssessmentStatus": 0,
        "physicianVisitId": 287675,
        "scheduleId": 4502,
        "patientId": 0,
        "uhid": 0,
        "mobileNo": "9790533287",
        "age": "",
        "age1": null,
        "patientName": "Mr.GOVINDARAJAN",
        "appointmentDate": "2026-04-30T10:20:00",
        "appointmentStatus": 0,
        "attendedStatus": 0,
        "visitPurpose": 0,
        "isPreBooked": 1,
        "refUId": 10012640,
        "refernceNumber": "C60401570729",
        "remarks": "c",
        "attendedTime": "0001-01-01T00:00:00",
        "app_Status": "Fixed",
        "att_Status": "No Show",
        "purposeofVisit": "C",
        "consultantName": null,
        "opTimings": null,
        "createdOn": "2026-04-30T07:55:17.67",
        "createdUser": "Ms.Stephi A",
        "modifiedUser": null,
        "referedBy": "Self",
        "rowNumber": 5,
        "hmsId": null,
        "approxOPTime": "04/30/2026 09:40:00",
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
        "patientType": null,
        "gender": null,
        "sex": null,
        "address": null,
        "opdDocumentPath": null,
        "documentPath": "",
        "hasVitals": false,
        "admissionId": 0,
      },
      {
        "opAppointmentID": 1570779,
        "opAssessmentID": 0,
        "opAssessmentStatus": 0,
        "physicianVisitId": 287675,
        "scheduleId": 4502,
        "patientId": 0,
        "uhid": 0,
        "mobileNo": "8925227347",
        "age": "",
        "age1": null,
        "patientName": "Ms.NAGALAKSHMI",
        "appointmentDate": "2026-04-30T11:00:00",
        "appointmentStatus": 0,
        "attendedStatus": 0,
        "visitPurpose": 0,
        "isPreBooked": 1,
        "refUId": 10012825,
        "refernceNumber": "C60401570779",
        "remarks": "C",
        "attendedTime": "0001-01-01T00:00:00",
        "app_Status": "Fixed",
        "att_Status": "No Show",
        "purposeofVisit": "C",
        "consultantName": null,
        "opTimings": null,
        "createdOn": "2026-04-30T09:30:12.69",
        "createdUser": "Ms.Divya M",
        "modifiedUser": null,
        "referedBy": "Self",
        "rowNumber": 6,
        "hmsId": null,
        "approxOPTime": "04/30/2026 09:50:00",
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
        "patientType": null,
        "gender": null,
        "sex": null,
        "address": null,
        "opdDocumentPath": null,
        "documentPath": "",
        "hasVitals": false,
        "admissionId": 0,
      },
      {
        "opAppointmentID": 1570803,
        "opAssessmentID": 0,
        "opAssessmentStatus": 0,
        "physicianVisitId": 287675,
        "scheduleId": 4502,
        "patientId": 596650,
        "uhid": 604440,
        "mobileNo": "9962981408",
        "age": "",
        "age1": null,
        "patientName": "Mrs. RAMAMANI.P",
        "appointmentDate": "2026-04-30T00:00:00",
        "appointmentStatus": 0,
        "attendedStatus": 2,
        "visitPurpose": 0,
        "isPreBooked": 0,
        "refUId": 10012948,
        "refernceNumber": "C60401570803",
        "remarks": "",
        "attendedTime": "0001-01-01T00:00:00",
        "app_Status": "Walk-In",
        "att_Status": "Check-Out",
        "purposeofVisit": "C",
        "consultantName": null,
        "opTimings": null,
        "createdOn": "2026-04-30T10:00:24.63",
        "createdUser": "Ms.Jayakumari V",
        "modifiedUser": null,
        "referedBy": "Self",
        "rowNumber": 10,
        "hmsId": null,
        "approxOPTime": "04/30/2026 10:20:00",
        "procedures": null,
        "billNumber": "KMN2627OP41428",
        "billDate": "Apr 30 2026  9:34AM",
        "billedDate": "2026-04-30T09:34:28.58",
        "matchWith": null,
        "specialization": null,
        "modeOfBooking": 0,
        "bookingMode": "Walk-In",
        "day": 0,
        "month": null,
        "year": 0,
        "smsCount": null,
        "prescribed": null,
        "patientType": null,
        "gender": null,
        "sex": null,
        "address": null,
        "opdDocumentPath": null,
        "documentPath": "",
        "hasVitals": false,
        "admissionId": 3473538,
      },
      {
        "opAppointmentID": 1570805,
        "opAssessmentID": 0,
        "opAssessmentStatus": 0,
        "physicianVisitId": 287675,
        "scheduleId": 4502,
        "patientId": 596526,
        "uhid": 604315,
        "mobileNo": "9444752496",
        "age": "",
        "age1": null,
        "patientName": "Mr. VIJAYABASKAR.AK",
        "appointmentDate": "2026-04-30T00:00:00",
        "appointmentStatus": 0,
        "attendedStatus": 2,
        "visitPurpose": 1,
        "isPreBooked": 0,
        "refUId": 10012952,
        "refernceNumber": "R60401570805",
        "remarks": "",
        "attendedTime": "0001-01-01T00:00:00",
        "app_Status": "Walk-In",
        "att_Status": "Check-Out",
        "purposeofVisit": "R",
        "consultantName": null,
        "opTimings": null,
        "createdOn": "2026-04-30T10:00:58.073",
        "createdUser": "Ms.Jayakumari V",
        "modifiedUser": null,
        "referedBy": "Self",
        "rowNumber": 11,
        "hmsId": null,
        "approxOPTime": "04/30/2026 10:30:00",
        "procedures": null,
        "billNumber": "KMN2627OP41432",
        "billDate": "Apr 30 2026  9:36AM",
        "billedDate": "2026-04-30T09:36:52.88",
        "matchWith": null,
        "specialization": null,
        "modeOfBooking": 0,
        "bookingMode": "Walk-In",
        "day": 0,
        "month": null,
        "year": 0,
        "smsCount": null,
        "prescribed": null,
        "patientType": null,
        "gender": null,
        "sex": null,
        "address": null,
        "opdDocumentPath": null,
        "documentPath": "",
        "hasVitals": false,
        "admissionId": 3473547,
      },
      {
        "opAppointmentID": 1570899,
        "opAssessmentID": 0,
        "opAssessmentStatus": 0,
        "physicianVisitId": 287675,
        "scheduleId": 4502,
        "patientId": 536018,
        "uhid": 546617,
        "mobileNo": "9940546177",
        "age": "",
        "age1": "67 Years",
        "patientName": "Mr. GOVINDARAJ K",
        "appointmentDate": "2026-04-30T00:00:00",
        "appointmentStatus": 0,
        "attendedStatus": 2,
        "visitPurpose": 0,
        "isPreBooked": 0,
        "refUId": 10013477,
        "refernceNumber": "C60401570899",
        "remarks": "",
        "attendedTime": "0001-01-01T00:00:00",
        "app_Status": "Walk-In",
        "att_Status": "Check-Out",
        "purposeofVisit": "C",
        "consultantName": null,
        "opTimings": null,
        "createdOn": "2026-04-30T11:46:16.823",
        "createdUser": "Ms.Jayakumari V",
        "modifiedUser": null,
        "referedBy": "Self",
        "rowNumber": 18,
        "hmsId": null,
        "approxOPTime": "04/30/2026 11:00:00",
        "procedures": null,
        "billNumber": "KMN2627OP41539",
        "billDate": "Apr 30 2026 10:29AM",
        "billedDate": "2026-04-30T10:29:39.57",
        "matchWith": null,
        "specialization": null,
        "modeOfBooking": 0,
        "bookingMode": "Walk-In",
        "day": 0,
        "month": null,
        "year": 0,
        "smsCount": null,
        "prescribed": null,
        "patientType": null,
        "gender": null,
        "sex": null,
        "address": null,
        "opdDocumentPath": null,
        "documentPath": "",
        "hasVitals": false,
        "admissionId": 3473642,
      },
      {
        "opAppointmentID": 1570414,
        "opAssessmentID": 0,
        "opAssessmentStatus": 0,
        "physicianVisitId": 287675,
        "scheduleId": 4502,
        "patientId": 523773,
        "uhid": 534959,
        "mobileNo": "9840097521",
        "age": "",
        "age1": "76 Years",
        "patientName": "Mrs. M NIRMALA",
        "appointmentDate": "2026-04-30T10:40:00",
        "appointmentStatus": 0,
        "attendedStatus": 2,
        "visitPurpose": 0,
        "isPreBooked": 1,
        "refUId": 10010838,
        "refernceNumber": "C60401570414",
        "remarks": "c",
        "attendedTime": "0001-01-01T00:00:00",
        "app_Status": "Fixed",
        "att_Status": "Check-Out",
        "purposeofVisit": "R",
        "consultantName": null,
        "opTimings": null,
        "createdOn": "2026-04-29T14:15:56.09",
        "createdUser": "Ms.Jayakumari V",
        "modifiedUser": null,
        "referedBy": "Self",
        "rowNumber": 2,
        "hmsId": null,
        "approxOPTime": "04/30/2026 09:10:00",
        "procedures": null,
        "billNumber": "KMN2627OP41541",
        "billDate": "Apr 30 2026 10:32AM",
        "billedDate": "2026-04-30T10:32:24.51",
        "matchWith": null,
        "specialization": null,
        "modeOfBooking": 0,
        "bookingMode": "By Phone",
        "day": 0,
        "month": null,
        "year": 0,
        "smsCount": null,
        "prescribed": null,
        "patientType": null,
        "gender": null,
        "sex": null,
        "address": null,
        "opdDocumentPath": null,
        "documentPath": "",
        "hasVitals": false,
        "admissionId": 3473651,
      },
      {
        "opAppointmentID": 1570901,
        "opAssessmentID": 0,
        "opAssessmentStatus": 0,
        "physicianVisitId": 287675,
        "scheduleId": 4502,
        "patientId": 596655,
        "uhid": 604445,
        "mobileNo": "9940478972",
        "age": "",
        "age1": null,
        "patientName": "Mrs. R RAJESWARI",
        "appointmentDate": "2026-04-30T00:00:00",
        "appointmentStatus": 0,
        "attendedStatus": 2,
        "visitPurpose": 0,
        "isPreBooked": 0,
        "refUId": 10013481,
        "refernceNumber": "C60401570901",
        "remarks": "",
        "attendedTime": "0001-01-01T00:00:00",
        "app_Status": "Walk-In",
        "att_Status": "Check-Out",
        "purposeofVisit": "C",
        "consultantName": null,
        "opTimings": null,
        "createdOn": "2026-04-30T11:47:05.75",
        "createdUser": "Ms.Jayakumari V",
        "modifiedUser": null,
        "referedBy": "Self",
        "rowNumber": 19,
        "hmsId": null,
        "approxOPTime": "04/30/2026 11:10:00",
        "procedures": null,
        "billNumber": "KMN2627OP41589",
        "billDate": "Apr 30 2026 10:52AM",
        "billedDate": "2026-04-30T10:52:52.657",
        "matchWith": null,
        "specialization": null,
        "modeOfBooking": 0,
        "bookingMode": "Walk-In",
        "day": 0,
        "month": null,
        "year": 0,
        "smsCount": null,
        "prescribed": null,
        "patientType": null,
        "gender": null,
        "sex": null,
        "address": null,
        "opdDocumentPath": null,
        "documentPath": "",
        "hasVitals": false,
        "admissionId": 3473694,
      },
      {
        "opAppointmentID": 1570802,
        "opAssessmentID": 0,
        "opAssessmentStatus": 0,
        "physicianVisitId": 287675,
        "scheduleId": 4502,
        "patientId": 596666,
        "uhid": 604455,
        "mobileNo": "9043492601",
        "age": "",
        "age1": null,
        "patientName": "Mr. SAIRAM MURALIDHARAN",
        "appointmentDate": "2026-04-30T10:10:00",
        "appointmentStatus": 0,
        "attendedStatus": 2,
        "visitPurpose": 0,
        "isPreBooked": 1,
        "refUId": 10012946,
        "refernceNumber": "C60401570802",
        "remarks": "c",
        "attendedTime": "0001-01-01T00:00:00",
        "app_Status": "Fixed",
        "att_Status": "Check-Out",
        "purposeofVisit": "C",
        "consultantName": null,
        "opTimings": null,
        "createdOn": "2026-04-30T09:59:38.123",
        "createdUser": "Ms.sangeetha",
        "modifiedUser": null,
        "referedBy": "Self",
        "rowNumber": 9,
        "hmsId": null,
        "approxOPTime": "04/30/2026 10:10:00",
        "procedures": null,
        "billNumber": "KMN2627OP41619",
        "billDate": "Apr 30 2026 11:05AM",
        "billedDate": "2026-04-30T11:05:29.243",
        "matchWith": null,
        "specialization": null,
        "modeOfBooking": 0,
        "bookingMode": "By Phone",
        "day": 0,
        "month": null,
        "year": 0,
        "smsCount": null,
        "prescribed": null,
        "patientType": null,
        "gender": null,
        "sex": null,
        "address": null,
        "opdDocumentPath": null,
        "documentPath": "",
        "hasVitals": false,
        "admissionId": 3473719,
      },
    ];
  }

  // ---------- Dialogs and UI Helpers ----------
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
                        // Only show action buttons if NOT hidden (Check-Out or Not Visited)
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
    String firstName =
        patient['firstName']?.toString() ?? _extractFirstName(name);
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
