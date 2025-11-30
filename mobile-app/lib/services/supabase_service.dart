import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

class SupabaseService {
  static SupabaseClient get client => Supabase.instance.client;
  
  // Auth
  static Future<AuthResponse> signIn(String email, String password) async {
    return await client.auth.signInWithPassword(
      email: email,
      password: password,
    );
  }
  
  static Future<void> signOut() async {
    await client.auth.signOut();
  }
  
  static User? get currentUser => client.auth.currentUser;
  
  // Alerts Stream
  static Stream<List<Map<String, dynamic>>> getAlertsStream() {
    return client
        .from('alerts')
        .stream(primaryKey: ['id'])
        .order('timestamp', ascending: false)
        .limit(100);
  }
  
  // Fetch Alert Details
  static Future<Map<String, dynamic>?> getAlert(String id) async {
    final response = await client
        .from('alerts')
        .select()
        .eq('id', id)
        .single();
    return response;
  }
  
  // Update Alert Status
  static Future<void> updateAlertStatus(String id, String status) async {
    await client
        .from('alerts')
        .update({'status': status, 'updated_at': DateTime.now().toIso8601String()})
        .eq('id', id);
  }
  
  // Register FCM Token
  static Future<void> registerDeviceToken(String token) async {
    final userId = currentUser?.id;
    if (userId == null) return;
    
    await client.from('user_devices').upsert({
      'user_id': userId,
      'fcm_token': token,
      'platform': 'android', // or 'ios'
      'updated_at': DateTime.now().toIso8601String(),
    });
  }
  
  // Trigger Panic (calls backend API)
  static Future<bool> triggerPanic(String cameraId, String backendUrl) async {
    try {
      final response = await http.post(
        Uri.parse('$backendUrl/panic'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'camera_id': cameraId,
          'user_id': currentUser?.id,
          'timestamp': DateTime.now().toIso8601String(),
        }),
      );
      
      return response.statusCode == 200;
    } catch (e) {
      print('Error triggering panic: $e');
      return false;
    }
  }
  
  // List Cameras
  static Future<List<Map<String, dynamic>>> getCameras() async {
    final userId = currentUser?.id;
    if (userId == null) return [];
    
    final response = await client
        .from('cameras')
        .select()
        .eq('owner_id', userId)
        .order('name', ascending: true);
    
    return List<Map<String, dynamic>>.from(response);
  }
}
