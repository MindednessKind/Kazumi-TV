import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';

Color get defaultKazumiSeed => defaultTargetPlatform == TargetPlatform.android
    ? const Color(0xFF3288C5)
    : Colors.green;

ThemeData oledDarkTheme(ThemeData defaultDarkTheme) {
  return defaultDarkTheme.copyWith(
    scaffoldBackgroundColor: Colors.black,
    colorScheme: defaultDarkTheme.colorScheme.copyWith(
      onPrimary: Colors.black,
      onSecondary: Colors.black,
      surface: Colors.black,
      onSurface: Colors.white,
    ),
  );
}
