// ignore: deprecated_member_use
import 'package:flutter/material.dart';

export 'package:heartwood/tree/tree_types.dart' show mixColor;

/// Color tokens for Heartwood, matching `docs/heartwood-ui-spec.md` §2 & §2.1.
abstract final class HeartwoodColors {
  static const Color skyDawn = Color(0xFFF1DCCB);
  static const Color skyDay = Color(0xFFE7EEE3);
  static const Color skyDusk = Color(0xFFDDB89E);
  static const Color skyNight = Color(0xFF1E2733);

  static const Color soilDark = Color(0xFF2A221C);
  static const Color soilBand = Color(0xFF3A2E25);
  static const Color textOnSoil = Color(0xFFEDE3D3);
  static const Color rootsHandle = Color(0xFFE9DCCB);

  static const Color primary = Color(0xFF2F5E3A);
  static const Color accentHeartwood = Color(0xFFC9A86A);
  static const Color slipScar = Color(0xFF8A5A3C);
  static const Color blossom = Color(0xFFF4BCCB);
  static const Color haze = Color(0xFFB8A57E);

  static const Color inkDay = Color(0xFF2B2A22);
  static const Color inkNight = Color(0xFF151A20);
  static const Color rootInk = Color(0xFF17110C);
  static const Color rootFill = Color(0xFF9C7F66);

  static const Color hintMainDay = Color(0xFF2E3B31);
  static const Color hintSubDay = Color(0xFF4A574D);
  static const Color hintMainNight = Color(0xFFEEF0E6);
  static const Color hintSubNight = Color(0xFFC9CFC4);

  static const Color glowWarm = Color(0xFFFFF4C8);
  static const Color rainDrop = Color(0xFF6F8796);
  static const Color windGust = Color(0xFFB9862F);
  static const Color frostDot = Color(0xFFEEF3F7);
  static const Color starLight = Color(0xFFF3EFD9);
  static const Color moonCream = Color(0xFFF1EBCF);

  static const Color breathingOverlayBg = Color(0xDBE9EFE6);
  static const Color breathingRingStroke = Color(0xFF5E8F55);
  static const Color breathingRingFill = Color(0x1F5E8F55);
  static const Color breathingText = Color(0xFF1F3B2A);
  static const Color breathingBody = Color(0xFF33453A);

  static const Color sheetWarmBg = Color(0xFFF5F2EB);
  static const Color dialogWarmBg = Color(0xFFF8F6F0);
  static const Color sheetDragPill = Color(0xFFC9C3B6);
  static const Color chipBorder = Color(0xFFCFC8BA);
  static const Color chipOffText = Color(0xFF2F3D33);
  static const Color weatherOverline = Color(0xFF6B7F6E);
  static const Color gapPillTrack = Color(0xFFECE8DE);
  static const Color gapRowDivider = Color(0xFFE3DED2);
  static const Color gapAccent = Color(0xFF5E8A45);

  static const Color rootsCardBg = Color(0xFF3A2F27);
  static const Color rootsHeading = Color(0xFFF6EEE2);
  static const Color rootsMuted = Color(0xFFCDBFAC);
  static const Color rootsBody = Color(0xFFD9CCBA);
  static const Color rootsSubtle = Color(0xFFB3A491);
  static const Color rootsSource = Color(0xFFA39581);
  static const Color rootsDivider = Color(0xFF54463B);
  static const Color rootsTrack = Color(0xFF45392F);
  static const Color rootsBarFill = Color(0xFF8DB36F);
  static const Color rootsCalendarClean = Color(0xFF5E8A45);
  static const Color rootsCalendarFuture = Color(0xFF7D6E5E);
  static const Color rootsAgeCardBg = Color(0xFF33402F);
  static const Color rootsAgeTitle = Color(0xFFF1F5EA);
  static const Color rootsAgeBody = Color(0xFFD8E2CF);
  static const Color rootsAgeSource = Color(0xFFAFC0A4);
  static const Color rootsDisclaimer = Color(0xFF9E8F7C);

  static const Color settingsBg = Color(0xFFEEF2EA);
  static const Color settingsSection = Color(0xFF5A6B5D);
  static const Color settingsDivider = Color(0xFFE3E8DF);
  static const Color settingsChevron = Color(0xFF7B8A7E);
  static const Color settingsSwitchOff = Color(0xFFB9C2B5);
  static const Color settingsLabRowBg = Color(0xFFFBF6EA);
}

/// Application theme using the locally bundled Manrope font.
abstract final class HeartwoodTheme {
  static ThemeData light() {
    return ThemeData(
      useMaterial3: true,
      fontFamily: 'Manrope',
      colorScheme: ColorScheme.fromSeed(
        seedColor: HeartwoodColors.primary,
        primary: HeartwoodColors.primary,
        surface: HeartwoodColors.skyDay,
      ),
      scaffoldBackgroundColor: HeartwoodColors.skyDay,
    );
  }
}
