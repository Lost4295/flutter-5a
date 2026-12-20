import 'package:material_ui/material_ui.dart';

const playerColors = [Colors.blue, Colors.red, Colors.green, Colors.purple];

Color playerColor(int slot) => playerColors[slot % playerColors.length];
