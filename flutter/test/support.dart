import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:masareef/drive.dart';
import 'package:masareef/store.dart';

/// Keeps everything in memory, like a phone's storage.
class MemoryDisk implements Disk {
  final map = <String, String>{};
  @override
  Future<String?> get(String key) async => map[key];
  @override
  Future<void> set(String key, String? value) async => value == null ? map.remove(key) : map[key] = value;
}

/// Stands in for Google Drive.
class MemoryRemote implements Remote {
  final files = <String, String>{};
  Exception? problem;
  int writes = 0;
  Future<void> Function()? whileReading;
  @override
  Future<List<RemoteFile>> read() async {
    if (problem case final p?) throw p;
    final list = [for (final e in files.entries) (id: e.key, text: e.value)];
    await whileReading?.call();
    return list;
  }

  @override
  Future<void> write(String? id, String text) async {
    writes++;
    files[id ?? 'f${files.length}'] = text;
  }

  @override
  Future<void> delete(String id) async => files.remove(id);
}

/// A backup made by the web app, with invented data around 10 February 2026.
String webBackup() => File('test/sample.json').readAsStringSync();
Object? webBackupJson() => jsonDecode(webBackup());

Future<void> loadFont() => (FontLoader('Alexandria')..addFont(Future.value(ByteData.sublistView(File('assets/Alexandria.ttf').readAsBytesSync())))).load();
