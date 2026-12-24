import 'package:fl_clash/common/common.dart'
    hide AppShape, AppRadius, AppCorner, BuildContextExtension, ColorExtension;
import 'package:fl_clash/providers/config.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/views/config/general.dart';
import 'package:fl_clash/views/config/network.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart' hide commonDuration, showSheet;
import 'package:prism_ui/prism_ui.dart' as pr;

import '../prism_cards.dart';

class _QuickSwitchCard extends ConsumerWidget {
  const _QuickSwitchCard({
    required this.label,
    required this.glyph,
    this.itemsBuilder,
    required this.selector,
    required this.onChanged,
  });

  final String label;
  final Glyph glyph;
  final List<Widget> Function(WidgetRef ref)? itemsBuilder;
  final ProviderListenable<bool> selector;
  final void Function(WidgetRef ref, bool value) onChanged;

  void _showOptions(
    BuildContext context,
    List<Widget> Function(WidgetRef ref) itemsBuilder,
  ) {
    showSheet(
      context: context,
      builder: (_) {
        return AdaptiveSheetScaffold(
          body: Builder(
            builder: (context) => pr.MeasureScope(
              measure: pr.Measure.of(context, 1),
              child: Consumer(
                builder: (_, ref, _) => ListView(
              padding: sectionPagePadding,
                  children: [
                    generateSectionV3(isFirst: true, items: itemsBuilder(ref)),
                  ],
                ),
              ),
            ),
          ),
          title: label,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appLocalizations = currentAppLocalizations;
    final itemsBuilder = this.itemsBuilder;
    final value = ref.watch(selector);
    return SizedBox(
      height: getWidgetHeight(1),
      child: DashboardCard(
        onPressed: itemsBuilder == null
            ? () => onChanged(ref, !value)
            : () => _showOptions(context, itemsBuilder),
        child: Row(
          spacing: 12,
          children: [
            GlyphIcon(glyph, size: 22, color: context.colorScheme.primary),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyle.callout.of(context, emphasized: true),
                  ),
                  Text(
                    itemsBuilder == null
                        ? appLocalizations.toggle
                        : appLocalizations.options,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: dashboardCardNoteOf(context),
                  ),
                ],
              ),
            ),
            Switch(
              value: value,
              onChanged: (next) => onChanged(ref, next),
            ),
          ],
        ),
      ),
    );
  }
}

class TUNButton extends StatelessWidget {
  const TUNButton({super.key});

  @override
  Widget build(BuildContext context) {
    return _QuickSwitchCard(
      label: currentAppLocalizations.tun,
      glyph: AppGlyphs.layers,
      itemsBuilder: (_) => [
        if (system.isDesktop) const TUNItem(),
        const TunStackItem(),
        const TunMtuItem(),
      ],
      selector: patchClashConfigProvider.select((state) => state.tun.enable),
      onChanged: (ref, value) {
        ref
            .read(patchClashConfigProvider.notifier)
            .update((state) => state.copyWith.tun(enable: value));
      },
    );
  }
}

class SystemProxyButton extends StatelessWidget {
  const SystemProxyButton({super.key});

  @override
  Widget build(BuildContext context) {
    return _QuickSwitchCard(
      label: currentAppLocalizations.systemProxy,
      glyph: AppGlyphs.shuffle,
      itemsBuilder: (_) => const [SystemProxyItem(), BypassDomainItem()],
      selector: networkSettingProvider.select((state) => state.systemProxy),
      onChanged: (ref, value) {
        ref
            .read(networkSettingProvider.notifier)
            .update((state) => state.copyWith(systemProxy: value));
      },
    );
  }
}

class VpnButton extends StatelessWidget {
  const VpnButton({super.key});

  @override
  Widget build(BuildContext context) {
    return _QuickSwitchCard(
      label: 'VPN',
      glyph: AppGlyphs.vpn,
      itemsBuilder: (_) => const [
        VPNItem(),
        VpnSystemProxyItem(),
        TunStackItem(),
        TunMtuItem(),
      ],
      selector: vpnSettingProvider.select((state) => state.enable),
      onChanged: (ref, value) {
        ref
            .read(vpnSettingProvider.notifier)
            .update((state) => state.copyWith(enable: value));
      },
    );
  }
}

class AllowLanButton extends StatelessWidget {
  const AllowLanButton({super.key});

  @override
  Widget build(BuildContext context) {
    return _QuickSwitchCard(
      label: currentAppLocalizations.allowLan,
      glyph: AppGlyphs.devices,
      itemsBuilder: (ref) => [
        const AllowLanItem(),
        const PortItem(),
        const AuthenticationItem(),
        if (ref.watch(
          networkSettingProvider.select((state) => state.authentication.enable),
        )) ...const [AuthenticationAccountItem(), AuthenticationPasswordItem()],
      ],
      selector: patchClashConfigProvider.select((state) => state.allowLan),
      onChanged: (ref, value) {
        ref
            .read(patchClashConfigProvider.notifier)
            .update((state) => state.copyWith(allowLan: value));
      },
    );
  }
}

class Ipv6Button extends StatelessWidget {
  const Ipv6Button({super.key});

  @override
  Widget build(BuildContext context) {
    return _QuickSwitchCard(
      label: 'IPv6',
      glyph: AppGlyphs.language,
      selector: patchClashConfigProvider.select((state) => state.ipv6),
      onChanged: (ref, value) {
        ref
            .read(patchClashConfigProvider.notifier)
            .update((state) => state.copyWith(ipv6: value));
      },
    );
  }
}

class ExternalControllerButton extends StatelessWidget {
  const ExternalControllerButton({super.key});

  @override
  Widget build(BuildContext context) {
    return _QuickSwitchCard(
      label: currentAppLocalizations.externalController,
      glyph: AppGlyphs.code,
      itemsBuilder: (_) => const [ExternalControllerItem()],
      selector: patchClashConfigProvider.select(
        (state) => state.externalController.isNotEmpty,
      ),
      onChanged: (ref, value) {
        ref
            .read(patchClashConfigProvider.notifier)
            .update(
              (state) => state.copyWith(
                externalController: value
                    ? '$localhost:$defaultExternalControllerPort'
                    : '',
              ),
            );
      },
    );
  }
}
