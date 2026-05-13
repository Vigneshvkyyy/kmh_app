import 'package:flutter/material.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;



class WalkInApiPage extends StatefulWidget {
  const WalkInApiPage({super.key});

  @override
  State<WalkInApiPage> createState() => _WalkInApiPageState();
}

class _WalkInApiPageState extends State<WalkInApiPage> {
  // Controllers for input fields
  final TextEditingController _physicianVisitIdController =
      TextEditingController(text: '288228');
  final TextEditingController _billNumberController = TextEditingController(
    text: 'KMN2627OP50453',
  );
  final TextEditingController _createdByController = TextEditingController(
    text: '2708',
  );
  final TextEditingController _tokenController = TextEditingController(
    text: 'eyJhbGciOiJSUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJWaWduZXNoUiIsIlJvbGUiOiJEZXZlbG9wbWVudCxPbmxpbmVVc2VyLElNUyBVc2VyIiwianRpIjoiYmRlYjBjMjgtMWE1OC00Nzg2LWEyN2EtMWEyZjBhMWViOWE1IiwiZXhwIjoxNzc4MTQ4ODA5LCJpc3MiOiJLbWhPbmVBUEkiLCJhdWQiOiJLbWhPbmVVc2VyIn0.ROOgtY11e3GJfOt_XxQjB44uRUc122g_11IjfwGtVPcMc_TPrB9VDuC8q5efZ1dDeo2gkrE3xKmbqngKmGvf-SDppLzGnbxf8u_TZJ6B1zkI_t1udpwafKohfFTUw-o0I48L28US3i8FkpT2qJNJwP3R7qD3ZFW5K46rYxgfYpG4U4BAJyQMoaSrIvWe-wUHYhjwSpyuzeJqPUAhOKBO6mJKCyLPfBOwp__RKhjNzzE4-BvvnEiOEQBLKfYRd8N5uU-LmwoEbDrNyW1aE74vmHRvLt2qi3aYtuY5Jouv0O5Na5Ly2Dmei4OBQlVMtibLAu_ud7oZEWMNI5-DMlHNB31T0lkrKzPLBOAOza7UhhwgopR0fuH9dxhmMPWhMk9mpqoor4ovkTMuCaySPsyucqzsVjAPW_vhoOtBPRPBw5h4spXvD3oyayoXE9RGmEM7y2ZBZ3YzbbYWCQawERSKnEF28ecIrCXpHwqFvoIsnY_zHhBJnsMuJKYtIg0RfnQqkjiwPUpGmf8Mmxm-XDQeGQXX2_CkpgOdMyqqbkeLfSd_-dKBwJASc-kbK3MNYQV1AdP9ebU1JO-6HKVgRFSvPFy7YM7ZdEm6ypbOCdit5seQiX9t6XqfLRZbgz1T5RXMv1p7v9mMdSwBfV8w3tRdikNHTnsqSi_C9G_COwK2TQw',
  );

  // State variables
  bool _checkIn = true;
  bool _isLoading = false;
  String _responseData = 'No data yet.\nPress the button to test the API.';
  Color _responseColor = Colors.grey;

  // API URL
  final String _baseUrl =
      'https://drkmh.net/OneApi/api/v2/opdp/add/Assessment/WalkinPatient/300300';

  Future<void> _testWalkInApi() async {
    setState(() {
      _isLoading = true;
      _responseData = '⏳ Sending request...';
      _responseColor = Colors.blue;
    });

    try {
      // Build URL with query parameters
      final Uri uri = Uri.parse(_baseUrl).replace(
        queryParameters: {
          'PhysicianVisitId': _physicianVisitIdController.text,
          'BillNumber': _billNumberController.text,
          'CheckIn': _checkIn.toString(),
          'CreatedBy': _createdByController.text,
        },
      );

      print('🌐 API URL: $uri');

      // Set headers with Bearer token
      final Map<String, String> headers = {
        'Authorization': 'Bearer ${_tokenController.text}',
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      };

      // Make POST request
      final http.Response response = await http.post(uri, headers: headers);

      print('📊 Status Code: ${response.statusCode}');
      print('📝 Response Body: ${response.body}');

      // Parse JSON response
      final Map<String, dynamic> jsonResponse = json.decode(response.body);

      // Format response for display
      String formattedResponse = '';

      // Status indicator
      if (response.statusCode == 200) {
        formattedResponse += '✅ SUCCESS (200 OK)\n';
        formattedResponse += '━━━━━━━━━━━━━━━━━━━━━━━━━━\n\n';
      } else {
        formattedResponse += '❌ ERROR (${response.statusCode})\n';
        formattedResponse += '━━━━━━━━━━━━━━━━━━━━━━━━━━\n\n';
      }

      // Response data
      formattedResponse += '📦 Response Data:\n';
      formattedResponse += '─────────────────────────\n\n';

      // Success status
      formattedResponse += 'Success: ${jsonResponse['success']}\n';
      formattedResponse += 'Status Code: ${jsonResponse['statusCode']}\n';
      formattedResponse += 'Message: ${jsonResponse['message'] ?? 'null'}\n\n';

      // Data object
      if (jsonResponse['data'] != null) {
        formattedResponse += '📋 Data Details:\n';
        formattedResponse += '─────────────────────────\n';
        formattedResponse +=
            'Return Value: ${jsonResponse['data']['returnValue']}\n';
        formattedResponse += 'Value: ${jsonResponse['data']['value']}\n';
        formattedResponse +=
            'Info Message: ${jsonResponse['data']['infoMessage']}\n';

        if (jsonResponse['data']['groupText'] != null) {
          formattedResponse +=
              'Group Text: ${jsonResponse['data']['groupText']}\n';
        }
      }

      // Full JSON (formatted)
      formattedResponse += '\n📄 Full JSON Response:\n';
      formattedResponse += '─────────────────────────\n';
      formattedResponse += const JsonEncoder.withIndent(
        '  ',
      ).convert(jsonResponse);

      setState(() {
        _responseData = formattedResponse;
        _responseColor = response.statusCode == 200 ? Colors.green : Colors.red;
        _isLoading = false;
      });

      // Show snackbar
      if (response.statusCode == 200 && jsonResponse['success'] == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle, color: Colors.white),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    jsonResponse['data']['infoMessage'] ??
                        'Patient check-in successful!',
                  ),
                ),
              ],
            ),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 3),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.error, color: Colors.white),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text('API call failed. Check response for details.'),
                ),
              ],
            ),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 3),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        );
      }
    } catch (e) {
      setState(() {
        _responseData =
            '❌ EXCEPTION OCCURRED\n'
            '━━━━━━━━━━━━━━━━━━━━━━\n\n'
            'Error: ${e.toString()}\n\n'
            'Please check:\n'
            '• Internet connection\n'
            '• API URL is correct\n'
            '• Server is running\n'
            '• Bearer token is valid';
        _responseColor = Colors.red;
        _isLoading = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Connection Error: ${e.toString()}'),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 4),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: AppBar(
        title: const Text('Walk-In Patient API Test'),
        backgroundColor: Colors.green.shade700,
        foregroundColor: Colors.white,
        elevation: 2,
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header Card
            Card(
              elevation: 4,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  gradient: LinearGradient(
                    colors: [Colors.green.shade600, Colors.green.shade400],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    const Icon(
                      Icons.directions_walk,
                      size: 50,
                      color: Colors.white,
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Walk-In Patient API',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text(
                        'POST /Assessment/WalkinPatient/300300',
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.white,
                          fontFamily: 'monospace',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 20),

            // Bearer Token Section
            Card(
              elevation: 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.security, color: Colors.green.shade700),
                        const SizedBox(width: 8),
                        const Text(
                          'Authentication',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _tokenController,
                      decoration: InputDecoration(
                        labelText: 'Bearer Token',
                        hintText: 'Enter your bearer token here',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        prefixIcon: const Icon(Icons.key),
                        suffixIcon: IconButton(
                          icon: const Icon(Icons.clear),
                          onPressed: () => _tokenController.clear(),
                        ),
                      ),
                      obscureText: true,
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 16),

            // Parameters Section
            Card(
              elevation: 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.settings, color: Colors.green.shade700),
                        const SizedBox(width: 8),
                        const Text(
                          'Parameters',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // PhysicianVisitId
                    TextField(
                      controller: _physicianVisitIdController,
                      decoration: InputDecoration(
                        labelText: 'PhysicianVisitId',
                        hintText: 'Enter physician visit ID',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        prefixIcon: const Icon(Icons.person),
                        filled: true,
                        fillColor: Colors.grey.shade50,
                      ),
                      keyboardType: TextInputType.number,
                    ),

                    const SizedBox(height: 12),

                    // BillNumber
                    TextField(
                      controller: _billNumberController,
                      decoration: InputDecoration(
                        labelText: 'BillNumber',
                        hintText: 'Enter bill number',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        prefixIcon: const Icon(Icons.receipt_long),
                        filled: true,
                        fillColor: Colors.grey.shade50,
                      ),
                    ),

                    const SizedBox(height: 12),

                    // CreatedBy
                    TextField(
                      controller: _createdByController,
                      decoration: InputDecoration(
                        labelText: 'CreatedBy',
                        hintText: 'Enter created by user ID',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        prefixIcon: const Icon(Icons.person_add),
                        filled: true,
                        fillColor: Colors.grey.shade50,
                      ),
                      keyboardType: TextInputType.number,
                    ),

                    const SizedBox(height: 16),

                    // CheckIn Toggle
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: _checkIn
                            ? Colors.green.shade50
                            : Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: _checkIn ? Colors.green : Colors.grey,
                          width: 1.5,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Icon(
                                _checkIn
                                    ? Icons.check_circle
                                    : Icons.check_circle_outline,
                                color: _checkIn ? Colors.green : Colors.grey,
                                size: 28,
                              ),
                              const SizedBox(width: 12),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Check In',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    _checkIn
                                        ? 'Patient will be checked in'
                                        : 'Patient will not be checked in',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey.shade600,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          Switch(
                            value: _checkIn,
                            activeColor: Colors.green,
                            onChanged: (value) {
                              setState(() {
                                _checkIn = value;
                              });
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 24),

            // Test Button
            SizedBox(
              height: 56,
              child: ElevatedButton.icon(
                onPressed: _isLoading ? null : _testWalkInApi,
                icon: _isLoading
                    ? const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.send_rounded, size: 24),
                label: Text(
                  _isLoading ? 'TESTING API...' : 'TEST WALK-IN API',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green.shade600,
                  foregroundColor: Colors.white,
                  elevation: 4,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  disabledBackgroundColor: Colors.grey.shade400,
                ),
              ),
            ),

            const SizedBox(height: 24),

            // Response Section
            Card(
              elevation: 3,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: _responseColor.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(
                            Icons.terminal,
                            color: _responseColor,
                            size: 24,
                          ),
                        ),
                        const SizedBox(width: 12),
                        const Text(
                          'API Response',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Container(
                      width: double.infinity,
                      constraints: const BoxConstraints(
                        minHeight: 200,
                        maxHeight: 500,
                      ),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade900,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: _responseColor, width: 2),
                      ),
                      child: SingleChildScrollView(
                        child: SelectableText(
                          _responseData,
                          style: TextStyle(
                            fontSize: 13,
                            fontFamily: 'monospace',
                            color: _responseColor == Colors.green
                                ? Colors.green.shade300
                                : _responseColor == Colors.red
                                ? Colors.red.shade300
                                : Colors.grey.shade300,
                            height: 1.5,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 16),

            // URL Preview
            Card(
              elevation: 1,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.link,
                          color: Colors.amber.shade700,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          'Request URL Preview',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.amber.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.amber.shade200),
                      ),
                      child: SelectableText(
                        '$_baseUrl\n'
                        '?PhysicianVisitId=${_physicianVisitIdController.text}'
                        '&BillNumber=${_billNumberController.text}'
                        '&CheckIn=$_checkIn'
                        '&CreatedBy=${_createdByController.text}',
                        style: TextStyle(
                          fontSize: 12,
                          fontFamily: 'monospace',
                          color: Colors.brown.shade700,
                          height: 1.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _physicianVisitIdController.dispose();
    _billNumberController.dispose();
    _createdByController.dispose();
    _tokenController.dispose();
    super.dispose();
  }
}
