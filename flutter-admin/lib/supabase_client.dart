// Prime Heaven Admin — Supabase PostgREST client.
//
// The web Admin App talks to Supabase with raw PostgREST calls and the
// anon/publishable key (client/src/supabase.ts). This client does exactly
// the same thing in Dart: no supabase_flutter dependency, no Auth — the
// app opens straight into the console (Jabir's no-login decision) and the
// anon key + RLS is the only access control.
//
// Every request sends `apikey` and `Authorization: Bearer <anon key>`.
// Writes use `Prefer: return=representation` so the saved row comes back.

import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'supabase_config.dart';

class SupabaseException implements Exception {
  final String message;
  final String? details;
  const SupabaseException(this.message, [this.details]);

  @override
  String toString() =>
      details == null ? message : '$message ($details)';
}

class Supa {
  static String get _base => '${SupabaseConfig.url}/rest/v1';

  static Map<String, String> get _headers => {
        'apikey': SupabaseConfig.anonKey,
        'Authorization': 'Bearer ${SupabaseConfig.anonKey}',
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      };

  static Map<String, String> get _writeHeaders => {
        ..._headers,
        'Prefer': 'return=representation',
      };

  static Never _throw(http.Response res) {
    try {
      final body = jsonDecode(res.body);
      if (body is Map<String, dynamic>) {
        throw SupabaseException(
          body['message']?.toString() ?? 'Request failed (${res.statusCode})',
          body['details']?.toString() ?? body['hint']?.toString(),
        );
      }
    } catch (e) {
      if (e is SupabaseException) rethrow;
    }
    throw SupabaseException(
        'Request failed (${res.statusCode})', res.body);
  }

  /// GET /rest/v1/<table>?select=...&<filters>&order=...&limit=...
  /// `params` are passed verbatim as PostgREST query parameters.
  static Future<List<Map<String, dynamic>>> list(
    String table, {
    String select = '*',
    Map<String, String> params = const {},
    int? limit,
    int? offset,
  }) async {
    final query = <String, String>{'select': select, ...params};
    if (limit != null) query['limit'] = limit.toString();
    if (offset != null) query['offset'] = offset.toString();
    final uri = Uri.parse('$_base/$table').replace(queryParameters: query);
    final res = await http.get(uri, headers: _headers);
    if (res.statusCode < 200 || res.statusCode >= 300) _throw(res);
    final decoded = jsonDecode(res.body);
    if (decoded is List) {
      return decoded
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
    }
    return <Map<String, dynamic>>[];
  }

  /// GET one row by an equality filter, e.g. getOne('products', 'id', 12).
  static Future<Map<String, dynamic>?> getOne(
    String table,
    String column,
    Object value, {
    String select = '*',
  }) async {
    final rows = await list(table,
        select: select,
        params: {'$column': 'eq.$value'},
        limit: 1);
    return rows.isEmpty ? null : rows.first;
  }

  /// POST /rest/v1/<table> — returns the inserted row.
  static Future<Map<String, dynamic>> insert(
    String table,
    Map<String, dynamic> body,
  ) async {
    final uri = Uri.parse('$_base/$table');
    final res = await http.post(uri,
        headers: _writeHeaders, body: jsonEncode(body));
    if (res.statusCode < 200 || res.statusCode >= 300) _throw(res);
    final decoded = jsonDecode(res.body);
    if (decoded is List && decoded.isNotEmpty) {
      return Map<String, dynamic>.from(decoded.first as Map);
    }
    if (decoded is Map<String, dynamic>) return decoded;
    return <String, dynamic>{};
  }

  /// PATCH /rest/v1/<table>?<column>=eq.<value> — returns the updated row.
  static Future<Map<String, dynamic>> update(
    String table,
    String column,
    Object value,
    Map<String, dynamic> body,
  ) async {
    final uri = Uri.parse('$_base/$table').replace(
      queryParameters: {column: 'eq.$value'},
    );
    final res = await http.patch(uri,
        headers: _writeHeaders, body: jsonEncode(body));
    if (res.statusCode < 200 || res.statusCode >= 300) _throw(res);
    final decoded = jsonDecode(res.body);
    if (decoded is List && decoded.isNotEmpty) {
      return Map<String, dynamic>.from(decoded.first as Map);
    }
    if (decoded is Map<String, dynamic>) return decoded;
    return <String, dynamic>{};
  }

  /// DELETE /rest/v1/<table>?<column>=eq.<value>.
  static Future<void> delete(
    String table,
    String column,
    Object value,
  ) async {
    final uri = Uri.parse('$_base/$table').replace(
      queryParameters: {column: 'eq.$value'},
    );
    final res = await http.delete(uri, headers: {
      ..._headers,
      'Prefer': 'return=minimal',
    });
    if (res.statusCode < 200 || res.statusCode >= 300) _throw(res);
  }


  // -------------------------------------------------------------------------
  // Storage (store logo file in the public store-assets bucket)
  // -------------------------------------------------------------------------

  static String publicStorageUrl(String bucket, String path) =>
      '${SupabaseConfig.url}/storage/v1/object/public/$bucket/$path';

  /// POST /storage/v1/object/<bucket>/<path> — uploads raw bytes.
  static Future<void> uploadStorageObject(
    String bucket,
    String path,
    Uint8List bytes,
    String contentType, {
    bool upsert = false,
  }) async {
    final uri = Uri.parse(
        '${SupabaseConfig.url}/storage/v1/object/$bucket/$path');
    final res = await (upsert ? http.put : http.post)(
      uri,
      headers: {
        'apikey': SupabaseConfig.anonKey,
        'Authorization': 'Bearer ${SupabaseConfig.anonKey}',
        'Content-Type': contentType,
        'x-upsert': upsert ? 'true' : 'false',
        'cache-control': '3600',
      },
      body: bytes,
    );
    if (res.statusCode < 200 || res.statusCode >= 300) _throw(res);
  }

  /// DELETE /storage/v1/object/<bucket>/<path> — removes one file.
  static Future<void> deleteStorageObject(String bucket, String path) async {
    final uri = Uri.parse(
        '${SupabaseConfig.url}/storage/v1/object/$bucket/$path');
    final res = await http.delete(uri, headers: {
      'apikey': SupabaseConfig.anonKey,
      'Authorization': 'Bearer ${SupabaseConfig.anonKey}',
    });
    if (res.statusCode < 200 || res.statusCode >= 300) _throw(res);
  }

  /// POST /rest/v1/rpc/<fn> — returns the decoded JSON (object, list or
  /// scalar, depending on the function).
  static Future<dynamic> rpc(
    String fn,
    Map<String, dynamic> params,
  ) async {
    final uri = Uri.parse('$_base/rpc/$fn');
    final res = await http.post(uri,
        headers: _headers, body: jsonEncode(params));
    if (res.statusCode < 200 || res.statusCode >= 300) _throw(res);
    return jsonDecode(res.body);
  }
}
