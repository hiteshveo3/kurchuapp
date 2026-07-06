import 'dart:convert';
import 'package:http/http.dart' as http;

void main() async {
  final url = Uri.parse(
    'https://qbgsrhurzxuzliuskxqk.supabase.co/auth/v1/signup',
  );
  final response = await http.post(
    url,
    headers: {
      'apikey': 'sb_publishable_NvfDBeEeyskH8lGDd9c1Lg_wK9iTJcZ',
      'Content-Type': 'application/json',
    },
    body: jsonEncode({
      'email': 'asad@gmail.com',
      'password': '553134',
      'data': {'name': 'Asad', 'role': 'admin'},
    }),
  );
}
