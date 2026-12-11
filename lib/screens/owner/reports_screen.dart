import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/format.dart';
import '../../widgets/app_card.dart';
import '../../widgets/filter_bar.dart';
import '../../widgets/section_header.dart';

const _ink = AppColors.textPrimary;
const _muted = AppColors.textSecondary;
const _good = AppColors.success;
const _bad = AppColors.error;

class _Report {
  const _Report({
    required this.heading,
    required this.unit,
    required this.previous,
    required this.sales,
    required this.gallons,
    required this.cash,
    required this.gcash,
    required this.completed,
    required this.cancelled,
    required this.chartTitle,
    required this.values,
    required this.labels,
    required this.fullLabels,
  });

  final String heading; // "Total sales today"
  final String unit; // "hour", "day", "week"
  final String previous; // "yesterday", "last week"
  final int sales;
  final int gallons;
  final int cash;
  final int gcash;
  final int completed;
  final int cancelled;
  final String chartTitle;
  final List<int> values;
  final List<String> labels; // short labels under each bar
  final List<String> fullLabels; // readable names for the insights

  int get peakIndex => values.indexOf(values.reduce((a, b) => a > b ? a : b));
  int get lowIndex => values.indexOf(values.reduce((a, b) => a < b ? a : b));
  int get peak => values[peakIndex];
  int get low => values[lowIndex];
  int get average => (values.reduce((a, b) => a + b) / values.length).round();
}

// Sample report data. Replace with real queries when a backend exists.
const List<_Report> _reports = [
  _Report(
    heading: 'Total sales today',
    unit: 'hour',
    previous: 'yesterday',
    sales: 8450,
    gallons: 312,
    cash: 5915,
    gcash: 2535,
    completed: 38,
    cancelled: 1,
    chartTitle: 'Sales today',
    values: [650, 1100, 1950, 1400, 2150, 1200],
    labels: ['8AM', '10AM', '12PM', '2PM', '4PM', '6PM'],
    fullLabels: ['8 AM', '10 AM', '12 PM', '2 PM', '4 PM', '6 PM'],
  ),
  _Report(
    heading: 'Total sales this week',
    unit: 'day',
    previous: 'last week',
    sales: 52300,
    gallons: 1980,
    cash: 36610,
    gcash: 15690,
    completed: 312,
    cancelled: 8,
    chartTitle: 'Sales this week',
    values: [7400, 7900, 6700, 8300, 7600, 8450, 5950],
    labels: ['M', 'T', 'W', 'T', 'F', 'S', 'S'],
    fullLabels: [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ],
  ),
  _Report(
    heading: 'Total sales this month',
    unit: 'week',
    previous: 'last month',
    sales: 221400,
    gallons: 8350,
    cash: 154980,
    gcash: 66420,
    completed: 1310,
    cancelled: 29,
    chartTitle: 'Sales this month',
    values: [52100, 56800, 59000, 53500],
    labels: ['Wk 1', 'Wk 2', 'Wk 3', 'Wk 4'],
    fullLabels: ['Week 1', 'Week 2', 'Week 3', 'Week 4'],
  ),
];

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  int _period = 1;

  @override
  Widget build(BuildContext context) {
    final r = _reports[_period];
    final cashPct = (r.cash / r.sales * 100).round();
    final avgOrder = (r.sales / r.completed).round();
    final done = r.completed / (r.completed + r.cancelled);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      children: [
        const PageTitle('Sales and reports'),
        FilterBar(
          options: const ['Daily', 'Weekly', 'Monthly'],
          selected: _period,
          onChanged: (i) => setState(() => _period = i),
        ),
        const SizedBox(height: 24),

        // Summary: sits on the page, no card, so the chart is the only
        // raised element above the fold.
        Text(
          r.heading,
          style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
        ),
        const SizedBox(height: 4),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            _DeltaPill(text: '+8% vs ${r.previous}'),
            const SizedBox(width: 10),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Text(
                  peso(r.sales),
                  style: const TextStyle(
                    fontSize: 38,
                    height: 1.1,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -1,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        IntrinsicHeight(
          child: Row(
            children: [
              Expanded(
                child: _Figure(
                  icon: LucideIcons.droplet,
                  label: 'Gallons sold',
                  value: '${r.gallons}',
                ),
              ),
              const _VDivider(),
              Expanded(
                child: _Figure(label: 'Orders', value: '${r.completed}'),
              ),
              const _VDivider(),
              Expanded(
                child: _Figure(
                  label: 'Average order',
                  value: peso(avgOrder),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),

        // The one featured element: the sales chart.
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(r.chartTitle, style: context.tTitle),
              const SizedBox(height: 4),
              Text.rich(
                TextSpan(
                  style: const TextStyle(
                    fontSize: 13,
                    height: 1.4,
                    color: AppColors.textSecondary,
                  ),
                  children: [
                    TextSpan(text: 'Best ${r.unit} was '),
                    TextSpan(
                      text: r.fullLabels[r.peakIndex],
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const TextSpan(text: ' at '),
                    TextSpan(
                      text: peso(r.peak),
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              _SalesChart(
                values: r.values,
                labels: r.labels,
                peakIndex: r.peakIndex,
                average: r.average,
              ),
              const SizedBox(height: 20),
              _Fact(
                color: AppColors.primaryDark,
                label: 'Highest sale',
                detail: r.fullLabels[r.peakIndex],
                value: peso(r.peak),
              ),
              const _HairLine(),
              _Fact(
                color: AppColors.primary.withValues(alpha: 0.35),
                label: 'Lowest sale',
                detail: r.fullLabels[r.lowIndex],
                value: peso(r.low),
              ),
              const _HairLine(),
              _Fact(
                color: AppColors.textSecondary,
                label: 'Average per ${r.unit}',
                detail: 'Dashed line on chart',
                value: peso(r.average),
              ),
            ],
          ),
        ),

        // Payment methods
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Payment methods', style: context.tTitle),
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  height: 12,
                  child: Row(
                    children: [
                      Expanded(
                        flex: r.cash,
                        child: const ColoredBox(color: AppColors.primary),
                      ),
                      const SizedBox(width: 3),
                      Expanded(
                        flex: r.gcash,
                        child: const ColoredBox(color: AppColors.primaryDark),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 6),
              _Method(
                color: AppColors.primary,
                label: 'Cash',
                amount: peso(r.cash),
                percent: '$cashPct%',
              ),
              const _HairLine(),
              _Method(
                color: AppColors.primaryDark,
                label: 'GCash',
                amount: peso(r.gcash),
                percent: '${100 - cashPct}%',
              ),
            ],
          ),
        ),

        // Order summary
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: Text('Order summary', style: context.tTitle)),
                  Text(
                    '${(done * 100).toStringAsFixed(1)}% completed',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: done,
                  minHeight: 8,
                  color: AppColors.success,
                  backgroundColor: AppColors.error.withValues(alpha: 0.25),
                ),
              ),
              const SizedBox(height: 6),
              _StatusRow(
                color: _good,
                label: 'Completed',
                value: '${r.completed}',
              ),
              const _HairLine(),
              _StatusRow(
                color: _bad,
                label: 'Cancelled',
                value: '${r.cancelled}',
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Custom bar chart. The best bar is dark and carries a value tag;
/// every other bar is a soft tint. A dashed line marks the average.
class _SalesChart extends StatelessWidget {
  const _SalesChart({
    required this.values,
    required this.labels,
    required this.peakIndex,
    required this.average,
  });

  final List<int> values;
  final List<String> labels;
  final int peakIndex;
  final int average;

  static const double _barArea = 120;
  static const double _tagArea = 28;
  static const double _labelArea = 22;

  @override
  Widget build(BuildContext context) {
    final maxV = values.reduce((a, b) => a > b ? a : b);
    final avgHeight = average / maxV * _barArea;

    return SizedBox(
      height: _tagArea + _barArea + _labelArea,
      child: Stack(
        children: [
          Positioned(
            left: 0,
            right: 0,
            bottom: _labelArea + avgHeight,
            child: const _DashedLine(),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < values.length; i++)
                Expanded(
                  child: _BarColumn(
                    fraction: values[i] / maxV,
                    label: labels[i],
                    tag: i == peakIndex ? peso(values[i]) : null,
                    isPeak: i == peakIndex,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BarColumn extends StatelessWidget {
  const _BarColumn({
    required this.fraction,
    required this.label,
    required this.isPeak,
    this.tag,
  });

  final double fraction;
  final String label;
  final bool isPeak;
  final String? tag;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        SizedBox(
          height: _SalesChart._tagArea,
          child: tag == null
              ? null
              : OverflowBox(
                  maxWidth: 90,
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primaryDark,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        tag!,
                        maxLines: 1,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
        ),
        TweenAnimationBuilder<double>(
          tween: Tween<double>(end: fraction),
          duration: const Duration(milliseconds: 450),
          curve: Curves.easeOutCubic,
          builder: (context, f, _) => Container(
            height: _SalesChart._barArea * f,
            constraints: const BoxConstraints(maxWidth: 34),
            margin: const EdgeInsets.symmetric(horizontal: 4),
            decoration: BoxDecoration(
              color: isPeak
                  ? AppColors.primaryDark
                  : AppColors.primary.withValues(alpha: 0.35),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(8),
                bottom: Radius.circular(3),
              ),
            ),
          ),
        ),
        SizedBox(
          height: _SalesChart._labelArea,
          child: Align(
            alignment: Alignment.bottomCenter,
            child: Text(
              label,
              maxLines: 1,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: isPeak ? FontWeight.w700 : FontWeight.w500,
                color: isPeak ? AppColors.textPrimary : AppColors.textSecondary,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _DashedLine extends StatelessWidget {
  const _DashedLine();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final count = (c.maxWidth / 8).floor();
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(
            count,
            (_) => Container(
              width: 4,
              height: 1.2,
              color: AppColors.textSecondary.withValues(alpha: 0.5),
            ),
          ),
        );
      },
    );
  }
}

class _VDivider extends StatelessWidget {
  const _VDivider();

  @override
  Widget build(BuildContext context) => Container(
    width: 1,
    margin: const EdgeInsets.symmetric(horizontal: 14),
    color: AppColors.primaryLight,
  );
}

class _Fact extends StatelessWidget {
  const _Fact({
    required this.color,
    required this.label,
    required this.detail,
    required this.value,
  });

  final Color color;
  final String label;
  final String detail;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Container(
            width: 9,
            height: 9,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: _ink,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  detail,
                  style: const TextStyle(fontSize: 12, color: _muted),
                ),
              ],
            ),
          ),
          Text(
            value,
            textAlign: TextAlign.right,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: _ink,
            ),
          ),
        ],
      ),
    );
  }
}

class _HairLine extends StatelessWidget {
  const _HairLine();

  @override
  Widget build(BuildContext context) {
    return const Divider(height: 1, thickness: 1, color: AppColors.border);
  }
}

class _Figure extends StatelessWidget {
  const _Figure({required this.label, required this.value, this.icon});

  final String label;
  final String value;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 16, color: AppColors.primaryDark),
              const SizedBox(width: 4),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: _muted,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        SizedBox(
          width: double.infinity,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.center,
            child: Text(
              value,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: _ink,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _DeltaPill extends StatelessWidget {
  const _DeltaPill({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: _good.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            LucideIcons.trendingUp,
            size: 14,
            color: _good,
          ),
          const SizedBox(width: 4),
          Text(
            text,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: _good,
            ),
          ),
        ],
      ),
    );
  }
}

class _Method extends StatelessWidget {
  const _Method({
    required this.color,
    required this.label,
    required this.amount,
    required this.percent,
  });

  final Color color;
  final String label;
  final String amount;
  final String percent;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Container(
            width: 9,
            height: 9,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: _ink,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  '$percent of sales',
                  style: const TextStyle(fontSize: 12, color: _muted),
                ),
              ],
            ),
          ),
          Text(
            amount,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: _ink,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusRow extends StatelessWidget {
  const _StatusRow({
    required this.color,
    required this.label,
    required this.value,
  });

  final Color color;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Container(
            width: 9,
            height: 9,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: _ink,
              ),
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: _ink,
            ),
          ),
        ],
      ),
    );
  }
}
