import 'package:flutter/material.dart';

/// Corner radii: 12 / 20 / 28 / pill.
class AppRadius {
  AppRadius._();

  static const double sm = 12;
  static const double md = 20;
  static const double lg = 28;
  static const double pill = 999;

  static BorderRadius get small => BorderRadius.circular(sm);
  static BorderRadius get medium => BorderRadius.circular(md);
  static BorderRadius get large => BorderRadius.circular(lg);
  static BorderRadius get full => BorderRadius.circular(pill);
}
