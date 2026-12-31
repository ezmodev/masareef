import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:masareef/drive.dart';

void main() {
  test('creates, reads and replaces one file in the hidden app folder', () async {
    final asked = <http.Request>[];
    var stored = '';
    final drive = Drive(
      token: 'secret',
      client: MockClient((r) async {
        asked.add(r);
        if (r.method == 'POST') {
          // multipart: a line of dashes and the boundary, headers, a blank line, then the part
          final edge = RegExp('boundary=(.+)').firstMatch(r.headers['Content-Type']!)![1]!;
          final parts = r.body.split('--$edge').where((p) => p.contains('\r\n\r\n')).map((p) => p.substring(p.indexOf('\r\n\r\n') + 4).trimRight()).toList();
          expect(jsonDecode(parts[0]), {'name': 'masareef.json', 'parents': ['appDataFolder']});
          expect(r.body, endsWith('--$edge--'));
          stored = parts[1];
        } else if (r.method == 'PATCH') {
          stored = r.body;
        } else if (r.url.queryParameters['alt'] == 'media') {
          return http.Response.bytes(utf8.encode(stored), 200);
        }
        return http.Response(jsonEncode({'files': [if (stored != '') {'id': 'f1'}]}), 200);
      }),
    );
    expect(await drive.read(), isEmpty);
    await drive.write(null, '{"a":"أهلاً"}');
    expect(await drive.read(), [(id: 'f1', text: '{"a":"أهلاً"}')]);
    await drive.write('f1', '{"b":"مرتب"}');
    expect((await drive.read()).single.text, '{"b":"مرتب"}');
    expect(asked.every((r) => r.headers['Authorization'] == 'Bearer secret' && r.url.host == 'www.googleapis.com'), isTrue);
    expect(asked.first.url.queryParameters['spaces'], 'appDataFolder');
  });

  test('a refusal says why', () async {
    final drive = Drive(token: 'x', client: MockClient((_) async => http.Response('{"error":"Drive API disabled"}', 403)));
    await expectLater(drive.read(), throwsA(isA<DriveError>().having((e) => e.status, 'status', 403)));
  });
}
