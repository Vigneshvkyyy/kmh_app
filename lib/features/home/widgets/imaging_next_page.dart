// ignore_for_file: unused_element

import 'package:flutter/material.dart';

class ImagingListScreen extends StatelessWidget {
  const ImagingListScreen({super.key});

  // Extended sample data
  final List<Map<String, dynamic>> _imagingStudies = const [
    {
      'id': '1',
      'patientName': 'VENKATARAMAN RAMACHANDIRAN',
      'doctorName': 'Dr. DEVACHANDRAN.J',
      'studyType': 'CT CHEST / HRCT',
      'date': '01/Nov/2025',
      'amount': '7400',
      'status': 'Completed',
      'priority': 'High',
    },
    {
      'id': '2',
      'patientName': 'VENKATARAMAN RAMACHANDIRAN',
      'doctorName': 'Dr. DEVACHANDRAN.J',
      'studyType': 'CT Whole Abdomen Screening',
      'date': '01/Nov/2025',
      'amount': '9400',
      'status': 'Pending',
      'priority': 'Medium',
    },
    {
      'id': '3',
      'patientName': 'FIRDOUS AHMED',
      'doctorName': 'Dr. RAMKUMAR',
      'studyType': 'MRI Brain with Contrast',
      'date': '01/Nov/2025',
      'amount': '6100',
      'status': 'In Progress',
      'priority': 'High',
    },
    {
      'id': '4',
      'patientName': 'PRIYA SHARMA',
      'doctorName': 'Dr. ANITHA RAVI',
      'studyType': 'Ultrasound Abdomen',
      'date': '02/Nov/2025',
      'amount': '3200',
      'status': 'Completed',
      'priority': 'Low',
    },
    {
      'id': '5',
      'patientName': 'RAJESH KUMAR',
      'doctorName': 'Dr. SENTHIL NATHAN',
      'studyType': 'X-Ray Chest PA View',
      'date': '02/Nov/2025',
      'amount': '1800',
      'status': 'Completed',
      'priority': 'Low',
    },
    {
      'id': '6',
      'patientName': 'MEENA SUBRAMANIAM',
      'doctorName': 'Dr. DEVACHANDRAN.J',
      'studyType': 'Mammography Bilateral',
      'date': '03/Nov/2025',
      'amount': '5200',
      'status': 'Pending',
      'priority': 'Medium',
    },
    {
      'id': '7',
      'patientName': 'ARJUN REDDY',
      'doctorName': 'Dr. RAMKUMAR',
      'studyType': 'CT Angiography Coronary',
      'date': '03/Nov/2025',
      'amount': '12500',
      'status': 'In Progress',
      'priority': 'High',
    },
    {
      'id': '8',
      'patientName': 'SANGEETHA VENKAT',
      'doctorName': 'Dr. ANITHA RAVI',
      'studyType': 'PET CT Whole Body',
      'date': '04/Nov/2025',
      'amount': '18500',
      'status': 'Scheduled',
      'priority': 'High',
    },
    {
      'id': '9',
      'patientName': 'VIKRAM SINGH',
      'doctorName': 'Dr. SENTHIL NATHAN',
      'studyType': 'MRI Spine Cervical',
      'date': '04/Nov/2025',
      'amount': '7800',
      'status': 'Completed',
      'priority': 'Medium',
    },
    {
      'id': '10',
      'patientName': 'ANJALI PATEL',
      'doctorName': 'Dr. DEVACHANDRAN.J',
      'studyType': 'CT PNS Screening',
      'date': '05/Nov/2025',
      'amount': '6500',
      'status': 'Pending',
      'priority': 'Low',
    },
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        title: const Text(
          'Imaging Studies',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 20,
            color: Colors.white,
          ),
        ),
        centerTitle: true,
        backgroundColor: const Color(0xFF1976D2),
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [],
      ),
      body: Column(
        children: [
          // Summary Cards
          // _buildSummaryCards(),

          // List Header
          // _buildListHeader(),

          // Imaging Studies List
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxWidth > 600) {
                  return _buildDesktopListView();
                } else {
                  return _buildMobileListView();
                }
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDesktopHeader() {
    return const Row(
      children: [
        SizedBox(width: 40, child: Text('#', style: _headerTextStyle)),
        SizedBox(width: 16),
        Expanded(
          flex: 3,
          child: Text('PATIENT & DOCTOR', style: _headerTextStyle),
        ),
        Expanded(flex: 2, child: Text('STUDY TYPE', style: _headerTextStyle)),
        Expanded(child: Text('DATE', style: _headerTextStyle)),
        Expanded(child: Text('AMOUNT', style: _headerTextStyle)),
        Expanded(child: Text('STATUS', style: _headerTextStyle)),
        SizedBox(width: 40), // Space for action buttons
      ],
    );
  }

  Widget _buildMobileHeader() {
    return const Row(
      children: [
        SizedBox(width: 40, child: Text('#', style: _headerTextStyle)),
        SizedBox(width: 12),
        Expanded(child: Text('STUDY DETAILS', style: _headerTextStyle)),
        SizedBox(width: 8),
        Text('AMOUNT', style: _headerTextStyle),
        SizedBox(width: 40), // Space for action button
      ],
    );
  }

  Widget _buildDesktopListView() {
    return ListView.builder(
      itemCount: _imagingStudies.length,
      itemBuilder: (context, index) {
        final study = _imagingStudies[index];
        return _buildDesktopTile(study, index);
      },
    );
  }

  Widget _buildMobileListView() {
    return ListView.builder(
      itemCount: _imagingStudies.length,
      itemBuilder: (context, index) {
        final study = _imagingStudies[index];
        return _buildMobileTile(study, index);
      },
    );
  }

  Widget _buildDesktopTile(Map<String, dynamic> study, int index) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
        border: Border.all(color: Colors.grey.shade200, width: 1),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () {
            // Handle tile tap
          },
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                // Serial Number
                SizedBox(
                  width: 40,
                  child: Text(
                    study['id'],
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF1976D2),
                      fontSize: 16,
                    ),
                  ),
                ),
                const SizedBox(width: 16),

                // Patient and Doctor Details
                Expanded(
                  flex: 3,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        study['patientName'],
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                          color: Color(0xFF212121),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        study['doctorName'],
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF757575),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),

                const SizedBox(width: 16),

                // Study Type
                Expanded(
                  flex: 2,
                  child: Text(
                    study['studyType'],
                    style: const TextStyle(
                      fontSize: 13,
                      color: Color(0xFF424242),
                      fontWeight: FontWeight.w500,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),

                const SizedBox(width: 16),

                // Date
                Expanded(
                  child: Text(
                    study['date'],
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF424242),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),

                const SizedBox(width: 16),

                // Amount
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '₹${study['amount']}',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          color: Color(0xFF1976D2),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'INR',
                        style: TextStyle(
                          fontSize: 10,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(width: 16),

                // Status
                Expanded(child: _buildStatusChip(study['status'])),

                const SizedBox(width: 16),

                // Action Button
                IconButton(
                  icon: const Icon(Icons.more_vert, color: Color(0xFF757575)),
                  onPressed: () {
                    // Show options menu
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMobileTile(Map<String, dynamic> study, int index) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
        border: Border.all(color: Colors.grey.shade200, width: 1),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () {
            // Handle tile tap
          },
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header row with serial number and status
                Row(
                  children: [
                    Text(
                      '#${study['id']}',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1976D2),
                        fontSize: 14,
                      ),
                    ),
                    const Spacer(),
                    _buildStatusChip(study['status']),
                    const SizedBox(width: 8),
                    IconButton(
                      icon: const Icon(
                        Icons.more_vert,
                        size: 18,
                        color: Color(0xFF757575),
                      ),
                      onPressed: () {
                        // Show options menu
                      },
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                // Patient and Doctor
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      study['patientName'],
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                        color: Color(0xFF212121),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      study['doctorName'],
                      style: const TextStyle(
                        fontSize: 13,
                        color: Color(0xFF757575),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                // Study Type and Date
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Study Type',
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey.shade600,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            study['studyType'],
                            style: const TextStyle(
                              fontSize: 13,
                              color: Color(0xFF424242),
                              fontWeight: FontWeight.w500,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Date',
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey.shade600,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            study['date'],
                            style: const TextStyle(
                              fontSize: 13,
                              color: Color(0xFF424242),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                // Amount and Priority
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Amount',
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey.shade600,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '₹${study['amount']}',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                              color: Color(0xFF1976D2),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Priority',
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey.shade600,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 2),
                          _buildPriorityChip(study['priority']),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStatusChip(String status) {
    Color backgroundColor;
    Color textColor;

    switch (status) {
      case 'Completed':
        backgroundColor = const Color(0xFFE8F5E8);
        textColor = const Color(0xFF2E7D32);
        break;
      case 'In Progress':
        backgroundColor = const Color(0xFFE3F2FD);
        textColor = const Color(0xFF1976D2);
        break;
      case 'Pending':
        backgroundColor = const Color(0xFFFFF8E1);
        textColor = const Color(0xFFF57C00);
        break;
      case 'Scheduled':
        backgroundColor = const Color(0xFFF3E5F5);
        textColor = const Color(0xFF7B1FA2);
        break;
      default:
        backgroundColor = Colors.grey.shade200;
        textColor = Colors.grey.shade800;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        status,
        style: TextStyle(
          color: textColor,
          fontSize: 10,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildPriorityChip(String priority) {
    Color backgroundColor;
    Color textColor;

    switch (priority) {
      case 'High':
        backgroundColor = const Color(0xFFFFEBEE);
        textColor = const Color(0xFFC62828);
        break;
      case 'Medium':
        backgroundColor = const Color(0xFFFFF8E1);
        textColor = const Color(0xFFF9A825);
        break;
      case 'Low':
        backgroundColor = const Color(0xFFE8F5E8);
        textColor = const Color(0xFF2E7D32);
        break;
      default:
        backgroundColor = Colors.grey.shade200;
        textColor = Colors.grey.shade800;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        priority,
        style: TextStyle(
          color: textColor,
          fontSize: 10,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

const _headerTextStyle = TextStyle(
  fontWeight: FontWeight.bold,
  color: Color(0xFF1976D2),
  fontSize: 12,
  letterSpacing: 0.5,
);
