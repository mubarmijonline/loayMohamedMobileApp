// Joins the areas' fake website answers and previews into the harness.
import 'package:flutter/widgets.dart';

import 'attend.dart';
import 'exams.dart';
import 'library.dart';
import 'parent.dart';

Object? webAnswer(String sub, Map<String, dynamic> q) =>
    examsWeb(sub, q) ??
    libraryWeb(sub, q) ??
    attendWeb(sub, q) ??
    parentWeb(sub, q);

Map<String, Widget Function()> get areaScreens => {
      ...examsScreens,
      ...libraryScreens,
      ...attendScreens,
      ...parentScreens,
    };
