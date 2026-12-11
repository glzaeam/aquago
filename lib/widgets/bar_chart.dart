import 'package:material_ui/material_ui.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/text_styles.dart';
import '../core/utils/format.dart';

/// Bar chart in the same style as the Reports screen.
class SimpleBarChart extends StatelessWidget {
  const SimpleBarChart({
    super.key,
    required this.values,
    required this.labels,
    this.highlightIndex = -1,
    this.height = 110,
  });

  final List<int> values;
  final List<String> labels;
  final int highlightIndex;
  final double height;

  @override
  Widget build(BuildContext context) {
    // Starts at 0 so an empty or all-zero list never divides by zero.
    final maxValue = values.fold<int>(0, (a, b) => a > b ? a : b);
    final hasHighlight =
        highlightIndex >= 0 && highlightIndex < values.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (hasHighlight) ...[
          Text(
            maxValue == 0
                ? 'No sales yet'
                : '${labels[highlightIndex]}: ${peso(values[highlightIndex])}',
            style: context.tBody,
          ),
          const SizedBox(height: 12),
        ],
        SizedBox(
          height: height,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < values.length; i++)
                Expanded(
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 6),
                    height: maxValue == 0 || values[i] <= 0
                        ? 4
                        : (height * values[i] / maxValue).clamp(4, height),
                    decoration: BoxDecoration(
                      color: i == highlightIndex
                          ? AppColors.primaryDark
                          : const Color(0xFFAFD6EF),
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            for (final label in labels)
              Expanded(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: context.tBody.copyWith(fontSize: 11),
                ),
              ),
          ],
        ),
      ],
    );
  }
}