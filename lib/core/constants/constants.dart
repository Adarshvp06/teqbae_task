import 'package:flutter/material.dart';
import 'package:gap/gap.dart';

const double padding = 8;
const double paddingLarge = 16;
const double middlePadding = 25;
const double paddingXL = 32;
const double paddingXXL = 64;
const double paddingSmall = 4;
const double paddingTiny = 2;

const gap = Gap(padding);
const gapLarge = Gap(paddingLarge);
const gapXL = Gap(paddingXL);
const gapXXL = Gap(paddingXXL);
const gapSmall = Gap(paddingSmall);
const gapTiny = Gap(paddingTiny);

const double defaultBorderRadius = 12;

/// Every button in the app has this height and padding.
const double buttonHeight = 52;
const buttonPadding = EdgeInsets.symmetric(horizontal: 20, vertical: 14);

const double largeBorderRadius = 24;

const List<BoxShadow> appShadow = [
  BoxShadow(
    color: Color(0x0A000000),
    offset: Offset(0, 2),
    blurRadius: 8,
    spreadRadius: 0,
  ),
  BoxShadow(
    color: Color(0x05000000),
    offset: Offset(0, 6),
    blurRadius: 20,
    spreadRadius: -2,
  ),
];

const double opacityLow = 0.1;
const double opacityMedium = 0.2;
const double opacityStrong = 0.6;
const double opacityHigh = 0.8;

const Duration splashScreenDelay = Duration(seconds: 2);
