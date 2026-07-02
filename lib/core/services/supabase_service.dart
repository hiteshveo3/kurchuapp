import 'package:supabase_flutter/supabase_flutter.dart';

import '../constants/api_constants.dart';

abstract final class SupabaseService {
  static bool _isInitialized = false;

  static Future<void> initialize() async {
    if (!ApiConstants.hasSupabaseConfig) return;

    if (_isInitialized) return;

    try {
      await Supabase.initialize(
        url: ApiConstants.supabaseUrl,
        publishableKey: ApiConstants.supabaseAnonKey,
      );
      _isInitialized = true;
    } catch (_) {
      _isInitialized = false;
    }
  }

  static SupabaseClient? get client {
    if (!ApiConstants.hasSupabaseConfig || !_isInitialized) return null;
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }
}
