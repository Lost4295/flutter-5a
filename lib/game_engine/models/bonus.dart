import 'dart:ui';

enum BonusType {
  explosionRange,
  speed,
  bombCapacity,
  goldenFlame,
  vest,
  kick,
  disease, // Bonus de maladie
  extraLife, // Nouvelle vie
}

class Bonus {
  final int id;
  final BonusType type;
  Offset position;

  Bonus({required this.id, required this.type, required this.position});
}
