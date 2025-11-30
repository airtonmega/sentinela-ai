import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/alert.dart';
import '../services/supabase_service.dart';

// Provider para stream de alertas
final alertsStreamProvider = StreamProvider<List<Alert>>((ref) {
  return SupabaseService.getAlertsStream().map((data) {
    return data.map((json) => Alert.fromJson(json)).toList();
  });
});

// Provider para um alerta específico
final alertDetailsProvider = FutureProvider.family<Alert?, String>((ref, id) async {
  final data = await SupabaseService.getAlert(id);
  if (data != null) {
    return Alert.fromJson(data);
  }
  return null;
});
