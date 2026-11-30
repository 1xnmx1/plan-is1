import 'package:flutter_test/flutter_test.dart';
import 'package:quad/data/backend.dart';

void main() {
  test('adres Supabase jest porządkowany', () {
    for (final raw in [
      'https://abc.supabase.co',
      ' https://abc.supabase.co/ ',
      'abc.supabase.co',
      'https://abc.supabase.co/rest/v1/',
      '"https://abc.supabase.co"\n',
    ]) {
      expect(BackendConfig.normalizeUrl(raw), 'https://abc.supabase.co', reason: raw);
    }
  });
}
