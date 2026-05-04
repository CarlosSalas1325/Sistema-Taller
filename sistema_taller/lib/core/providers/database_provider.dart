import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../database/app_database.dart';
import '../database/seed_data.dart';

final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final databaseInitProvider = FutureProvider<void>((ref) async {
  final db = ref.watch(databaseProvider);
  await seedDatabase(db);
});
