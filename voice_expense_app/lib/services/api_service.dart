import 'dart:io';
import 'package:http/http.dart' as http;
import 'dart:convert';

class ApiService {
  // Replace with your Laptop's Local IP if testing on Phone
  // If on Simulator, 127.0.0.1 works.
  // For physical device, use your Mac's IP
  static const String baseUrl = 'http://192.168.29.204:8000'; 

  Future<Map<String, dynamic>> uploadVoice(String filePath) async {
    final uri = Uri.parse('$baseUrl/capture/voice');
    final request = http.MultipartRequest('POST', uri);
    
    request.files.add(await http.MultipartFile.fromPath('file', filePath));
    
    final streamedResponse = await request.send();
    final response = await http.Response.fromStream(streamedResponse);
    
    if (response.statusCode == 200) {
      return json.decode(response.body);
    } else {
      throw Exception('Failed to upload audio: ${response.statusCode}');
    }
  }

  Future<bool> deleteExpense(String title) async {
    try {
      final uri = Uri.parse('$baseUrl/expenses/${Uri.encodeComponent(title)}');
      final response = await http.delete(uri);
      
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return data['deleted'] == true;
      }
      return false;
    } catch (e) {
      print('Error deleting from MongoDB: $e');
      return false;
    }
  }

  /// Fetch all expenses from server (for sync on login)
  Future<List<Map<String, dynamic>>> fetchExpenses({String? authToken}) async {
    try {
      final uri = Uri.parse('$baseUrl/expenses/demo'); // Using demo for now
      final response = await http.get(uri);
      
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final expenses = data['expenses'] as List? ?? [];
        print('📥 Fetched ${expenses.length} expenses from server');
        return expenses.cast<Map<String, dynamic>>();
      }
      return [];
    } catch (e) {
      print('Error fetching expenses: $e');
      return [];
    }
  }
}
