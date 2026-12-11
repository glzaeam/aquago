import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';

extension AppText on BuildContext {
  TextTheme get _t => Theme.of(this).textTheme;

  TextStyle get tTitle => _t.titleMedium!.copyWith(fontSize: 14, height: 1.4);

  // Regular weight and grey, so titles stand out from details.
  TextStyle get tBody => _t.bodyMedium!.copyWith(
    fontSize: 13,
    height: 1.45,
    color: AppColors.textSecondary,
  );

  TextStyle get tBig => _t.titleLarge!.copyWith(fontSize: 20);

  TextStyle get tHeading =>
      _t.titleLarge!.copyWith(fontSize: 24, fontWeight: FontWeight.w700);
}