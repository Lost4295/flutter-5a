import 'dart:ui';

enum BonusType {
  explosionRange,
  speed,
  bombCapacity,
  goldenFlame,
  vest,
  kick,
}

class Bonus {
  final int id;
  final BonusType type;
  final Offset position;

  Bonus({
    required this.id,
    required this.type,
    required this.position,
  });
}