import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cart_buddy/theme/reochi_theme.dart';

void main() {
  group('ReoChi theme', () {
    test('light theme uses Material 3 and the violet brand palette', () {
      final theme = ReoChiTheme.light;

      expect(theme.useMaterial3, isTrue);
      expect(theme.colorScheme.primary, const Color(0xFF7048E8));
      expect(theme.scaffoldBackgroundColor, const Color(0xFFF8F5FC));
      expect(
        theme.navigationBarTheme.indicatorColor,
        theme.colorScheme.primaryContainer,
      );
    });

    test('dark theme preserves the same identity with readable surfaces', () {
      final theme = ReoChiTheme.dark;

      expect(theme.brightness, Brightness.dark);
      expect(theme.colorScheme.primary, const Color(0xFFB9A2FF));
      expect(theme.colorScheme.onSurface, isNot(theme.scaffoldBackgroundColor));
      expect(theme.useMaterial3, isTrue);
    });

    test('cards and inputs use rounded shared components', () {
      final theme = ReoChiTheme.light;

      expect(theme.cardTheme.shape, isA<RoundedRectangleBorder>());
      expect(theme.inputDecorationTheme.filled, isTrue);
      expect(
        theme.floatingActionButtonTheme.backgroundColor,
        theme.colorScheme.primary,
      );
    });
  });
}
