import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'app.dart';
import 'data/db/hive_db.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await HiveDb.init();
  runApp(const ProviderScope(child: MintApp()));
}
