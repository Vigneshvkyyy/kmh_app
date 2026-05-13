import 'package:flutter/material.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;



class AppointmentPage extends StatefulWidget {
  const AppointmentPage({super.key});

  @override
  State<AppointmentPage> createState() => _AppointmentPageState();
}

class _AppointmentPageState extends State<AppointmentPage> {
  // Controllers for input fields
  final TextEditingController _opAppointmentIDController =
      TextEditingController(text: '1574351');
  final TextEditingController _statusController = TextEditingController(
    text: '1',
  );
  final TextEditingController _billNumberController = TextEditingController(
    text: 'KMN2627OP50453',
  );
  final TextEditingController _physicianVisitIdController =
      TextEditingController(text: '288228');
  final TextEditingController _createdByController = TextEditingController(
    text: '2708',
  );
  final TextEditingController _remarksController = TextEditingController(
    text: 'remarks',
  );
  final TextEditingController _tokenController = TextEditingController(
    text: 'eyJhbGciOiJSUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJWaWduZXNoUiIsIlJvbGUiOiJEZXZlbG9wbWVudCxPbmxpbmVVc2VyLElNUyBVc2VyIiwianRpIjoiZTkyMGI4MDYtZDAyZC00M2I0LWJhYjUtMDU4OWU5YmNkM2ZjIiwiZXhwIjoxNzc4MTQ3NzM3LCJpc3MiOiJLbWhPbmVBUEkiLCJhdWQiOiJLbWhPbmVVc2VyIn0.etuSpwGyifVvYn4OZQdZYp2CCnXIBFuMRbFUJip4TrdcSbwLhPHraWl4twsjpQA-S_4CYdMECgUQAqJdVZZ3v5gqwnSKgau0T89EX2hHOrHgidkGPEpEyTOouhCCFTQPdbiZI7wJZy5qcr_sBBde6qBY6JTiY5wXJoKfqwSnpFHg0nx4xIn2_bG6ppEBsDHkTlBfR7q_Fb0ipitX6er9iJl1ZdTbI29AE11zcn-M4ldipgVG21z4bf4IkVgUUDQ_KO0YyQQrhVyP-E6-CvsiAim6c_QKY5QpUgcb_oIzSW8zCEz0sPJOGF-W742kURdd4GtOkZIa6APb52xgsX4I-htSL-4HA6nWptG0GfSgZnLjnS0XTxoLd8PCv1AU1kVVnk2NW0GVVLMs8Yekg10yd8Uua7HlHIOnXxx277hbxahP0IIl8OSpwHO_7ECyi-a80NTEpNJ9id7lp9B03xTMIb7euvM9sCWFhW4Lt2ITW8ApR9sNcxBTbd5CUUkz6CQHszHqcJXKpsbqsNUTOc0PGwVxhO652EDLrGsJOR-p4ISNEwapBCKOnvBqO17pUOt1xp-JM1geOrNbeEEXI1hWJxuYAGKChCaM4UPTfvOsNRA8AHEEsEaDmJzYVOVOyzG3g_swCUfgzslcT2vWJsolmZy7qTHzj5HV46wqAyOm1-4',
  );

  // Loading state
  bool _isLoading = false;

  // Response data
  String _responseData = 'No data yet. Press the button to make API call.';
  Color _responseColor = Colors.grey;

  // API URL
  final String _baseUrl =
      'https://drkmh.net/OneApi/api/v2/opdp/add/Assessment/AppointmentPatient/300300';

  // Make API call
  Future<void> _makeApiCall() async {
    setState(() {
      _isLoading = true;
      _responseData = 'Loading...';
      _responseColor = Colors.blue;
    });

    try {
      // Construct URL with query parameters
      final Uri uri = Uri.parse(_baseUrl).replace(
        queryParameters: {
          'OPAppointmentID': _opAppointmentIDController.text,
          'Status': _statusController.text,
          'BillNumber': _billNumberController.text,
          'PhysicianVisitId': _physicianVisitIdController.text,
          'CreatedBy': _createdByController.text,
          'Remarks': _remarksController.text,
        },
      );

      // Headers with bearer token
      final Map<String, String> headers = {
        'Authorization': 'Bearer ${_tokenController.text}',
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      };

      // Make POST request
      final http.Response response = await http.post(uri, headers: headers);

      // Parse response
      final Map<String, dynamic> jsonResponse = json.decode(response.body);

      // Format response for display
      String formattedResponse = '';
      formattedResponse += 'Status Code: ${response.statusCode}\n\n';
      formattedResponse += 'Response Body:\n';
      formattedResponse += const JsonEncoder.withIndent(
        '  ',
      ).convert(jsonResponse);

      // Extract and display specific fields
      if (jsonResponse['success'] == true && jsonResponse['data'] != null) {
        formattedResponse += '\n\n--- Extracted Data ---';
        formattedResponse +=
            '\nReturn Value: ${jsonResponse['data']['returnValue']}';
        formattedResponse += '\nValue: ${jsonResponse['data']['value']}';
        formattedResponse +=
            '\nMessage: ${jsonResponse['data']['infoMessage']}';
      }

      setState(() {
        _responseData = formattedResponse;
        _responseColor = response.statusCode == 200 ? Colors.green : Colors.red;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _responseData = 'Error: ${e.toString()}';
        _responseColor = Colors.red;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Appointment API Demo'),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header
            Card(
              color: Colors.blue.shade50,
              child: const Padding(
                padding: EdgeInsets.all(16.0),
                child: Column(
                  children: [
                    Icon(Icons.api, size: 40, color: Colors.blue),
                    SizedBox(height: 8),
                    Text(
                      'POST Appointment API',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Colors.blue,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 16),

            // Bearer Token Field
            TextField(
              controller: _tokenController,
              decoration: const InputDecoration(
                labelText: 'Bearer Token',
                hintText: '--',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.key),
              ),
              obscureText: true,
            ),

            const SizedBox(height: 16),

            // Input Fields
            const Text(
              'Parameters',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),

            const SizedBox(height: 8),

            TextField(
              controller: _opAppointmentIDController,
              decoration: const InputDecoration(
                labelText: 'OPAppointmentID',
                border: OutlineInputBorder(),
              ),
            ),

            const SizedBox(height: 8),

            TextField(
              controller: _statusController,
              decoration: const InputDecoration(
                labelText: 'Status',
                border: OutlineInputBorder(),
              ),
              keyboardType: TextInputType.number,
            ),

            const SizedBox(height: 8),

            TextField(
              controller: _billNumberController,
              decoration: const InputDecoration(
                labelText: 'BillNumber',
                border: OutlineInputBorder(),
              ),
            ),

            const SizedBox(height: 8),

            TextField(
              controller: _physicianVisitIdController,
              decoration: const InputDecoration(
                labelText: 'PhysicianVisitId',
                border: OutlineInputBorder(),
              ),
              keyboardType: TextInputType.number,
            ),

            const SizedBox(height: 8),

            TextField(
              controller: _createdByController,
              decoration: const InputDecoration(
                labelText: 'CreatedBy',
                border: OutlineInputBorder(),
              ),
              keyboardType: TextInputType.number,
            ),

            const SizedBox(height: 8),

            TextField(
              controller: _remarksController,
              decoration: const InputDecoration(
                labelText: 'Remarks',
                border: OutlineInputBorder(),
              ),
            ),

            const SizedBox(height: 20),

            // API Call Button
            ElevatedButton(
              onPressed: _isLoading ? null : _makeApiCall,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: _isLoading
                  ? const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              Colors.white,
                            ),
                          ),
                        ),
                        SizedBox(width: 12),
                        Text('Calling API...'),
                      ],
                    )
                  : const Text('Make API Call', style: TextStyle(fontSize: 16)),
            ),

            const SizedBox(height: 20),

            // Response Display
            const Text(
              'Response:',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),

            const SizedBox(height: 8),

            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _responseColor),
              ),
              child: SelectableText(
                _responseData,
                style: TextStyle(
                  fontSize: 12,
                  fontFamily: 'monospace',
                  color: _responseColor,
                ),
              ),
            ),

            const SizedBox(height: 20),

            // API URL Preview
            const Text(
              'API URL:',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
            ),

            const SizedBox(height: 4),

            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.amber.shade50,
                borderRadius: BorderRadius.circular(4),
              ),
              child: SelectableText(
                '$_baseUrl\n?OPAppointmentID=${_opAppointmentIDController.text}'
                '&Status=${_statusController.text}'
                '&BillNumber=${_billNumberController.text}'
                '&PhysicianVisitId=${_physicianVisitIdController.text}'
                '&CreatedBy=${_createdByController.text}'
                '&Remarks=${_remarksController.text}',
                style: const TextStyle(fontSize: 11, fontFamily: 'monospace'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _opAppointmentIDController.dispose();
    _statusController.dispose();
    _billNumberController.dispose();
    _physicianVisitIdController.dispose();
    _createdByController.dispose();
    _remarksController.dispose();
    _tokenController.dispose();
    super.dispose();
  }
}
