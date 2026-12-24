import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/models/clash_config.dart';
import 'package:fl_clash/providers/config.dart';
import 'package:fl_clash/views/config/dns.dart';
import 'package:fl_clash/views/config/network.dart';
import 'package:fl_clash/views/config/ntp.dart';
import 'package:fl_clash/views/config/scripts.dart';
import 'package:fl_clash/views/config/sniffer.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/ui/list_item.dart';
import 'package:fl_clash/ui/scaffold/scaffold.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart';

import 'rules.dart';

class AdvancedConfigView extends StatelessWidget {
  const AdvancedConfigView({super.key});

  @override
  Widget build(BuildContext context) {
    final appLocalizations = context.appLocalizations;
    final List<Widget> items = [
      ListItem.open(
        title: Text(appLocalizations.network),
        subtitle: Text(appLocalizations.networkDesc),
        leading: const GlyphIcon(AppGlyphs.connections),
        widget: PrismPageScope(
          child: Scaffold(
            title: appLocalizations.network,
            actions: const [NetworkResetButton()],
            body: const NetworkListView(),
          ),
        ),
      ),
      ListItem.open(
        title: const Text('DNS'),
        subtitle: Text(appLocalizations.dnsDesc),
        leading: const GlyphIcon(AppGlyphs.dns),
        widget: PrismPageScope(
          child: Scaffold(
            title: 'DNS',
            actions: [
              Consumer(
                builder: (_, ref, _) {
                  return IconButton(
                    onPressed: () async {
                      final res = await dialogs.showMessage(
                        title: appLocalizations.reset,
                        message: TextSpan(text: appLocalizations.resetTip),
                      );
                      if (res != true) {
                        return;
                      }
                      ref
                          .read(patchClashConfigProvider.notifier)
                          .update((state) => state.copyWith(dns: defaultDns));
                    },
                    tooltip: appLocalizations.reset,
                    icon: const GlyphIcon(AppGlyphs.undo),
                  );
                },
              ),
            ],
            body: const DnsListView(),
          ),
        ),
      ),
      ListItem.open(
        title: const Text('NTP'),
        subtitle: Text(appLocalizations.ntpDesc),
        leading: const GlyphIcon(AppGlyphs.clock),
        widget: PrismPageScope(
          child: Scaffold(
            title: 'NTP',
            actions: [
              Consumer(
                builder: (_, ref, _) {
                  return IconButton(
                    onPressed: () async {
                      final res = await dialogs.showMessage(
                        title: appLocalizations.reset,
                        message: TextSpan(text: appLocalizations.resetTip),
                      );
                      if (res != true) {
                        return;
                      }
                      ref
                          .read(patchClashConfigProvider.notifier)
                          .update((state) => state.copyWith(ntp: defaultNtp));
                    },
                    tooltip: appLocalizations.reset,
                    icon: const GlyphIcon(AppGlyphs.undo),
                  );
                },
              ),
            ],
            body: const NtpListView(),
          ),
        ),
      ),
      ListItem.open(
        title: Text(appLocalizations.sniffer),
        subtitle: Text(appLocalizations.snifferDesc),
        leading: const GlyphIcon(AppGlyphs.radar),
        widget: PrismPageScope(
          child: Scaffold(
            title: appLocalizations.sniffer,
            actions: [
              Consumer(
                builder: (_, ref, _) {
                  return IconButton(
                    onPressed: () async {
                      final res = await dialogs.showMessage(
                        title: appLocalizations.reset,
                        message: TextSpan(text: appLocalizations.resetTip),
                      );
                      if (res != true) {
                        return;
                      }
                      ref
                          .read(patchClashConfigProvider.notifier)
                          .update(
                            (state) => state.copyWith(sniffer: defaultSniffer),
                          );
                    },
                    tooltip: appLocalizations.reset,
                    icon: const GlyphIcon(AppGlyphs.undo),
                  );
                },
              ),
            ],
            body: const SnifferListView(),
          ),
        ),
      ),
      ListItem.open(
        title: Text(appLocalizations.addedRules),
        subtitle: Text(appLocalizations.controlGlobalAddedRules),
        leading: const GlyphIcon(AppGlyphs.rules),
        widget: const AddedRulesView(),
      ),
      ListItem.open(
        title: Text(appLocalizations.script),
        subtitle: Text(appLocalizations.overrideScript),
        leading: const GlyphIcon(AppGlyphs.code),
        widget: const ScriptsView(),
      ),
    ];
    return PrismPageScope(
      child: Scaffold(
        title: appLocalizations.advancedConfig,
        body: SectionsView(children: [generateSection(items: items)]),
      ),
    );
  }
}
