import 'package:supabase_flutter/supabase_flutter.dart';

class Config {
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
}

SupabaseClient get supabase => Supabase.instance.client;
