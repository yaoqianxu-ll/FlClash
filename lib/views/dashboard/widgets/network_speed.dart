import 'package:fl_clash/common/common.dart'
    hide AppShape, AppRadius, AppCorner, BuildContextExtension, ColorExtension;
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/app.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart' hide commonDuration;

import '../prism_cards.dart';

const _minSpeedScale = 8 * 1024.0;

class NetworkSpeed extends StatelessWidget {
  const NetworkSpeed({super.key});

  Traffic _lastTraffic(FixedList<Traffic> traffics) {
    if (traffics.list.isEmpty) {
      return const Traffic();
    }
    return traffics.list.last;
  }

  @override
  Widget build(BuildContext context) {
    final appLocalizations = currentAppLocalizations;
    return SizedBox(
      height: getWidgetHeight(2),
      child: RepaintBoundary(
        child: DashboardCard(
          padding: dashboardCardPadding.copyWith(bottom: 8),
          child: Consumer(
            builder: (_, ref, _) {
              final traffics = ref.watch(trafficsProvider);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DashboardCardHeader(
                    glyph: AppGlyphs.speed,
                    title: appLocalizations.networkSpeed,
                    trailing: Text(
                      _lastTraffic(traffics).speedText,
                      style: dashboardCardNoteOf(context),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: LineChart.monotone(
                      values: [
                        for (final traffic in traffics.list)
                          traffic.speed.toDouble(),
                      ],
                      revision: traffics.revision,
                      capacity: trafficSampleLength,
                      minScale: _minSpeedScale,
                      color: context.colorScheme.primary,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
