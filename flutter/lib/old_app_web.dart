import 'package:web/web.dart';

/// Only reads: the first web app keeps its own copy.
String? readOldApp() => window.localStorage.getItem('masareef:v1');
