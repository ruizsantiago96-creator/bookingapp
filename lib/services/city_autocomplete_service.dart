import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

// Autocompletado de ciudades gratuito usando OpenStreetMap Nominatim + lista local de respaldo.
class CityAutocompleteService {
  static const List<String> _curated = [
    'Cancún, México',
    'Playa del Carmen, México',
    'Tulum, México',
    'Mérida, México',
    'Valle de Bravo, México',
    'Oaxaca, México',
    'Puebla, México',
    'Ciudad de México, México',
    'Guadalajara, México',
    'Monterrey, México',
    'Los Cabos, México',
    'Puerto Vallarta, México',
    'San Miguel de Allende, México',
    'Querétaro, México',
    'Guanajuato, México',
    'Barcelona, España',
    'Madrid, España',
  ];

  static String _fold(String input) {
    const map = {
      'á': 'a',
      'é': 'e',
      'í': 'i',
      'ó': 'o',
      'ú': 'u',
      'ü': 'u',
      'ñ': 'n',
    };
    final out = StringBuffer();
    for (final rune in input.trim().toLowerCase().runes) {
      final ch = String.fromCharCode(rune);
      out.write(map[ch] ?? ch);
    }
    return out.toString();
  }

  static List<String> localMatches(String query) {
    final q = _fold(query);
    if (q.isEmpty) return const [];
    return [
      for (final city in _curated)
        if (_fold(city).contains(q)) city,
    ];
  }

  static Future<List<String>> search(String query) async {
    final trimmed = query.trim();
    if (trimmed.length < 2) return localMatches(trimmed);

    final results = <String>[...localMatches(trimmed)];
    final seen = <String>{for (final r in results) _fold(r)};

    try {
      final uri = Uri.https('nominatim.openstreetmap.org', '/search', {
        'q': trimmed,
        'format': 'jsonv2',
        'addressdetails': '1',
        'accept-language': 'es',
        'limit': '6',
        'featuretype': 'city',
      });
      final response = await http
          .get(
            uri,
            headers: kIsWeb
                ? const {'Accept': 'application/json'}
                : const {
                    'Accept': 'application/json',
                    'User-Agent': 'bookingapp/1.0',
                  },
          )
          .timeout(const Duration(seconds: 3));

      if (response.statusCode == 200 && response.body.isNotEmpty) {
        final decoded = jsonDecode(response.body);
        if (decoded is List) {
          for (final item in decoded) {
            if (item is! Map<String, dynamic>) continue;
            final formatted = _formatPlace(item);
            if (formatted == null) continue;
            final key = _fold(formatted);
            if (seen.add(key)) {
              results.add(formatted);
            }
          }
        }
      }
    } catch (_) {
      // Offline or rate-limited: local curated suggestions still work.
    }

    return results.take(6).toList(growable: false);
  }

  static String? _formatPlace(Map<String, dynamic> item) {
    final address = item['address'];
    if (address is Map<String, dynamic>) {
      final city = (address['city'] ??
              address['town'] ??
              address['village'] ??
              address['municipality'] ??
              item['name'])
          ?.toString()
          .trim();
      final state = address['state']?.toString().trim();
      final country = address['country']?.toString().trim();
      if (city != null && city.isNotEmpty) {
        final parts = <String>[city];
        if (state != null && state.isNotEmpty && _fold(state) != _fold(city)) {
          parts.add(state);
        }
        if (country != null && country.isNotEmpty) {
          parts.add(country);
        }
        return parts.join(', ');
      }
    }
    final display = item['display_name']?.toString().trim();
    if (display == null || display.isEmpty) return null;
    final parts = display
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    if (parts.length >= 2) {
      return '${parts.first}, ${parts.last}';
    }
    return parts.isEmpty ? null : parts.first;
  }
}
