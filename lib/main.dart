import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'app/store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final db = await SharedPreferences.getInstance();
  runApp(
    ProviderScope(
      overrides: [store.overrideWith((_) => Studio(db))],
      child: const Migalka(),
    ),
  );
}
