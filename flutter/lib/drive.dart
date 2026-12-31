// The app's own hidden folder in the user's Google Drive. It cannot see any other file there.
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;

import 'config.dart';

typedef RemoteFile = ({String id, String text});

/// Where the shared copy is kept. Tests use one in memory.
abstract class Remote {
  /// Oldest first. There is normally one; two devices that start at the same moment can make two.
  Future<List<RemoteFile>> read();
  Future<void> write(String? id, String text);
  Future<void> delete(String id);
}

/// Google wants the user to press the button and agree again.
class NeedsSignIn implements Exception {}

class DriveError implements Exception {
  DriveError(this.status, this.body);
  final int status;
  final String body;
  @override
  String toString() => 'Drive answered $status: $body';
}

class Drive implements Remote {
  Drive({http.Client? client, @visibleForTesting this._token}) : _client = client ?? http.Client();

  static const _scopes = ['https://www.googleapis.com/auth/drive.appdata'];
  static const _name = 'masareef.json';
  static const available = !kIsWeb || googleWebClientId != '';

  final http.Client _client;
  static Future<void>? _ready;
  String? _token;

  static Future<void> _start() => _ready ??= GoogleSignIn.instance.initialize(clientId: kIsWeb ? googleWebClientId : null);
  static GoogleSignInAuthorizationClient get _auth => GoogleSignIn.instance.authorizationClient;

  /// Shows Google's own screen. Call it from a button press.
  Future<void> connect() async {
    await _start();
    _token = (await _auth.authorizeScopes(_scopes)).accessToken;
  }

  /// Forgets the account on this device. The copy in Drive stays, because other devices use it.
  Future<void> disconnect() async {
    await _start();
    if (_token case final t?) await _auth.clearAuthorizationToken(accessToken: t);
    _token = null;
    await GoogleSignIn.instance.signOut();
  }

  Future<String> _call(String method, Uri url, {String? body, String? type, bool retry = true}) async {
    if (_token == null) {
      await _start();
      _token = (await _auth.authorizationForScopes(_scopes))?.accessToken;
      if (_token == null) throw NeedsSignIn();
    }
    final request = http.Request(method, url)..headers['Authorization'] = 'Bearer $_token';
    if (type != null) request.headers['Content-Type'] = type;
    if (body != null) request.bodyBytes = utf8.encode(body);
    final answer = await http.Response.fromStream(await _client.send(request)).timeout(const Duration(seconds: 40));
    if (answer.statusCode == 401) {
      // The token ran out: drop it, and ask for a new one once.
      await _auth.clearAuthorizationToken(accessToken: _token!);
      _token = null;
      if (!retry) throw NeedsSignIn();
      return _call(method, url, body: body, type: type, retry: false);
    }
    final text = utf8.decode(answer.bodyBytes);
    if (answer.statusCode >= 300) throw DriveError(answer.statusCode, text);
    return text;
  }

  static Uri _url(String path, Map<String, String> query) => Uri.https('www.googleapis.com', path, query);

  @override
  Future<List<RemoteFile>> read() async {
    final list = await _call('GET', _url('/drive/v3/files', {'spaces': 'appDataFolder', 'q': "name = '$_name' and trashed = false", 'orderBy': 'createdTime', 'fields': 'files(id)'}));
    return [
      for (final f in (jsonDecode(list) as Map)['files'] as List)
        (id: (f as Map)['id'] as String, text: await _call('GET', _url('/drive/v3/files/${f['id']}', {'alt': 'media'}))),
    ];
  }

  @override
  Future<void> write(String? id, String text) async {
    if (id != null) {
      await _call('PATCH', _url('/upload/drive/v3/files/$id', {'uploadType': 'media'}), body: text, type: 'application/json; charset=utf-8');
      return;
    }
    const edge = 'masareef-part';
    final about = jsonEncode({'name': _name, 'parents': ['appDataFolder']});
    await _call(
      'POST',
      _url('/upload/drive/v3/files', {'uploadType': 'multipart'}),
      type: 'multipart/related; boundary=$edge',
      body: '--$edge\r\nContent-Type: application/json; charset=utf-8\r\n\r\n$about\r\n--$edge\r\nContent-Type: application/json; charset=utf-8\r\n\r\n$text\r\n--$edge--',
    );
  }

  @override
  Future<void> delete(String id) => _call('DELETE', _url('/drive/v3/files/$id', {}));
}
