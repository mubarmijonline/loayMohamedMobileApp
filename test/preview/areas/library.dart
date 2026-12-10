// Fake website answers and preview screens for one area of the app.
// Owned by that area's work; see test/preview/areas/all.dart.
import 'package:flutter/widgets.dart';

/// The website route's `data` for `/api/v1/web/<sub>`, or null if this
/// area does not answer it.
Object? libraryWeb(String sub, Map<String, dynamic> q) => null;

/// Extra previews: name -> screen. Names starting with "parent" sign in as
/// the parent.
final libraryScreens = <String, Widget Function()>{};
