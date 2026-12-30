import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:get_it/get_it.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:talker_flutter/talker_flutter.dart';

import '../../features/cloud/data/firebase_repository.dart';
import '../../features/cloud/data/services.dart';
import '../../features/cloud/domain/cafe.dart';
import '../../features/cloud/presentation/cubits.dart';

final di = GetIt.instance;
Future<void> inject(bool dev) async {
  final source = FirestoreSource(
    FirebaseFirestore.instance,
    FirebaseAuth.instance,
    FirebaseFunctions.instance,
  );
  di.registerSingleton<CafeRepository>(FirebaseCafeRepository(source));
  di.registerSingleton(WatchFeed(di<CafeRepository>()));
  di.registerFactory(BasketCubit.new);
  di.registerSingleton(
    Services(
      source.auth,
      source.db,
      FirebaseMessaging.instance,
      FirebaseDatabase.instance,
      FirebaseStorage.instance,
      FirebaseAnalytics.instance,
      await SharedPreferences.getInstance(),
      Talker(),
      dev,
      commands(di<CafeRepository>()),
    ),
  );
}
