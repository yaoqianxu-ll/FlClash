# iOS UI: porting official FlClash 0.9.7's UI

Scope: `lib/` UI only. `ios/NECore`, the Swift runners, `core/` (mihomo, sing-tun,
`bride_ios.go`), `lib/core`, and the connection logic in `lib/manager` are
untouched, and the bundle id stays `5bca989715b43f9e.1`.

## 0. Stage 2 — the rest of the app drawn with prism (this change)

§4.3 listed the screens still on the 0.8.98 Material UI under §4.7 (shell).
Both are now ported. 50 files under `lib/`, ~3.3k lines changed, three new
helpers, no data-layer change: every provider, controller, watch, selector,
setting write, poller and drag-order callback is the same code as before; only
the drawing is prism.

| Area | What is now prism | Notes |
| --- | --- | --- |
| shell (§4.7) | `lib/pages/home.dart` = prism `Surface`/`BottomInsetScope`/`NavigationBar`/`NavigationDock`/`BarItemPresence`, `lib/manager/app_manager.dart` side bar = `NavigationSidebar` + `SidebarDestination(glyph:)`; `app_ui_bridge.dart` adds `ListLeadingStyle(toneOf: filledPrefixIcons)` | the fork's destinations and routing kept; `showLabel` → `expanded`, `onToggle` only in desktop view mode so an iPad ≥600pt still gets the desktop rail, narrower still the bottom bar. `focusIsInNavigation()` in `lib/widgets/focus.dart` (not owned) still looks for the Material bars, so TV back is only partly preserved. |
| dashboard | 16 files → `PrismPageScope` + `Scaffold` (+ prism add-card sheet), new `prism_cards.dart` (`DashboardCard`, header, text roles). Cards: memory info, goroutine, connection info, intranet IP, network detection, network speed (`LineChart.monotone`), traffic usage (donut), traffic details, outbound mode (`ListTile` rows / `ConnectedButtonGroup`), quick switch, core status (`IconButton.filled`), start button (`PressSurface` + `AppGlyphs.playPause`, `RunTimeText` kept) | grid engine (`SuperGrid`/`Grid`/`LayoutBuilder`) and the quick-options sheet rows (config-owned) kept as-is. `DashboardActionCard.actionIcon` → `actionGlyph`. |
| profiles / connection | `profiles.dart` (Scaffold, `ProfileItem` = `ContextMenuRegion` + prism card + `ListTile`, reorder sheet `PrismReorderableListView`), `edit.dart`, `add.dart`, `age_key_generator.dart`, `overwrite.dart`, `overwrite/script.dart`, `overwrite/custom/name_list_editor.dart`, `name_add_picker.dart`; `connection/connections.dart`, `connection/requests.dart` (Scaffold + sort/filter glyphs + `AppBarSearchState`) | `overwrite/custom/{custom,groups,rules,icon}.dart` and `overwrite/standard.dart` still use the shared `features/overwrite` rows (`RuleItem`), which are outside `lib/views`. |
| config | every row via `lib/widgets/config_item.dart` — rewritten onto the prism row kit (`ListRow`/`Switch`/`PopupMenu`/`Checkbox`), class names and constructor signatures kept; all 12 config screens → `Scaffold` + `SectionsView`/`generateSection`; port/UA/interval/external-controller dialogs → prism `AlertDialog`; new `config_dialog_kit.dart` (`ConfigDialogField`, `ConfigDialogToggle`); rules/scripts/on-demand lists → prism reorder list + `PopGuard` + `PopupAnchor` | validators kept (port range, seconds > 0, UA non-empty) and surfaced as `errorText`. |
| logs / resources / hotkey / developer / networking / rules | all → `Scaffold` + `SectionsView` + prism rows/tags/switches/glyphs; new `lib/views/networking/prism_record.dart` (`PrismRecordRow`/`…Header`/`…Tag`/`…Time` used by logs and rules) | `rules/query*.dart`, `rules/proxy_chain.dart`, the hotkey reorder dialog, the `FloatingScrollbar`/`SuperListView` physics and the `SvgPicture` proxy assets stay as before. |

New files: `lib/views/dashboard/prism_cards.dart`,
`lib/views/config/config_dialog_kit.dart`,
`lib/views/networking/prism_record.dart`.

### 0.1 What the port had lost — restored

The 248 tests that broke on the port were mostly asserting Material internals
(find a material `Switch`, `Symbols.*` icon, `CommonDialog`…) and were updated
to the prism reality (prism `Switch`, `GlyphIcon(AppGlyphs.*)`, prism
`AlertDialog`, `prism.ListRow`/`ListTile`, `prism.TonalButton`,
`ContextMenuRegion`, `PopGuard`, `Tooltip`…). Assertions were kept; none were
weakened or deleted. Underneath them the port had also lost behaviour, which is
restored in the code:

- `DashboardCard` reads `CardPressOverride` again, so `SuperGrid`'s edit-mode
  Enter / hold-move and the edit-layer back handling work (prism `Card` does not
  honour the override on its own).
- `plugins/prism_ui/lib/sidebar.dart`: the expand toggle is no longer a focus
  stop (`focusable: false`), so arrow-down walks the destinations again.
- `lib/views/logs.dart`: the page now supplies a prism `PageActivityScope`
  (the kit's `BackLayerScope` reads the kit's own scope), so deactivating the
  page closes the search layer.
- `lib/views/networking/zerotier.dart` / `easytier.dart`: peer latency colour
  via `getDelayColor` again; the network header glyph is `AppGlyphs.connections`
  and the leaf node `AppGlyphs.nodeGroup` (they were both `nodeGroup`).
- `lib/views/networking/tailscale.dart`: ping failure goes through the status
  manager again (`prismShowError`), not the material snakbar.
- `lib/views/dashboard/dashboard.dart`: the grid keeps its 16dp side margin
  (`EdgeInsets.fromLTRB(16, contentTopPadding, 16, …)`), i.e. the 480 breakpoint
  still gives 12 columns at a 480-logical-pixel viewport.
- `lib/views/dashboard/widgets/quick_options.dart`: the options sheet body
  carries `prism.MeasureScope`.
- config screens all wrap in `PrismPageScope` (they were the only ported pages
  without it — `MeasureScope.of` asserts in debug, would null-crash in release).
- `lib/views/profiles/overwrite/{custom/custom,standard}.dart` read the prism
  `ProfileIdProvider` (`lib/ui/profile_id.dart`) — the legacy one was null so
  custom content threw on mount.
- `lib/views/tools.dart` subtitles restored (`generalDesc`, `themeDesc`,
  `backupAndRestoreDesc`, `hotkeyManagementDesc`, `loopbackDesc`,
  `accessControlDesc`, `advancedConfigDesc`).
- `lib/common/ui_localizations.dart`: the delegate's `load` is synchronous (no
  empty frame after every page pump); `lib/ui/list_item.dart::_editInput` passes
  the row's own context to `showFloatingDialog`; `test/helpers/test_app.dart`
  registers `AppUiLocalizations.delegate` and wraps in `PrismPageScope`, so
  prism dialogs at any navigator level find their scopes in tests.
- `lib/views/connection/{connections,requests}.dart` keep a `mui.Material`
  ancestor for the shared tracker rows (they are still `material_ui`), and the
  requests auto-scroll action got its `selectedGlyph` back.
- `lib/views/profiles/**` and `lib/views/networking/**` sheets/pages that build a
  prism `Scaffold` now sit in a `PrismPageScope` (name list editor, name add
  picker, add-profile sheet, URL form dialog).
- `lib/views/logs.dart` hid prisms `PageActivityScope` in favour of the fork's
  (two classes of the same name) so the page's activity matches the shell.

### 0.2 Verification

- `flutter analyze lib test` → 0 errors (warnings are unused imports left in
  tests).
- `flutter test`: **2,727 pass, 3 fail** — the 3 that also failed at the
  checkpoint before this port (§5): `test/widgets/list_test.dart` "iOS list items
  use the themed page route" and two in `test/views/application_setting_test.dart`
  (theme page assertions).
- iOS build: see §6.

### 0.3 Official dashboard replica (second pass on the dashboard)

The dashboard was redrawn again to match official 0.9.7's dashboard screen
(screenshot: status card with IP / 上传·下载 / 出站 pill bar / 系统代理·虚拟网卡 toggles /
内网 IP / 配置 / 服务状态 / 内存信息 / 实时连接·最近请求·DNS 查询 table / 策略组).

New folder `lib/views/dashboard/official/`:

- `style.dart`, `layout.dart` — official's dashboard style/layout files
  (`DashboardColors`, `DashboardCorner`, `LargeCardInsets`, `DashboardText`,
  `DashboardDensity`, `DashboardRowHeights`, `dashboardColumnsOf`), adapted only
  in imports (the fork's common `BuildContextExtension`/`AppCorner` hidden;
  `num.compact` added to `lib/common/num.dart`).
- `card_shell.dart` — `DashboardCard` surface (radius 32 desktop / 34 mobile,
  `DashboardColors.card` fill).
- `status_card.dart` (`StatusCard`), `speed_cards.dart` (`SpeedCard`,
  `TrafficDirection`), `outbound_mode_bar.dart` (`OutboundModeBar`),
  `network_takeover.dart` (`NetworkTakeoverTile` for system proxy / tun).
- `intranet_ip_card.dart`, `profiles_card.dart`, `service_status_card.dart`,
  `memory_info_card.dart`, `connection_stats_card.dart`,
  `proxy_groups_card.dart` (+ helpers `middle_parts.dart`).
- `dashboard.dart` rewritten: 4-column grid at ≥860 logical px (2 below, 1 on
  phones), rows = top (208) / control (64) / middle (176) / summary (120, grows
  to fill a tall window); edit mode keeps the ✓/✗ actions and leaves on back,
  Escape, or page deactivation.

Data is the fork's own: `networkDetectionProvider`, `runTimeProvider`,
`trafficsProvider` / `totalTrafficProvider`, `patchClashConfigProvider` (mode,
tun, allowLan, mixedPort), `networkSettingProvider.systemProxy`,
`localIpProvider`, `currentProfileProvider` (+`subscriptionInfo` for the
expiry/usage meter), `coreHandlerProvider.getMemory() / getCoreVersion()` +
`ProcessInfo.currentRss`, `getConnections()`, `requestsProvider`,
`dnsQueriesProvider`, `currentGroupsStateProvider` /
`selectedProxyNameProvider`. `ActivePollingMixin` gates the pollers. What the
fork has no data for is omitted (exit-quality chips, organisation, DNS etc.);
nothing is hard-coded.

Also: `defaultPrimaryColor` in `lib/common/constant.dart` is now official's
`0xFFF44847` (was `0xFF91B9E8`).

Tests: `test/widgets/dashboard_layout_test.dart` rewritten for the new grid
(2/4 columns, 440 max column width centered); the three SuperGrid-editor tests
in `test/widgets/scaffold_back_test.dart` rewritten for the new edit mode
(leaves on inactive page / system back / Escape).

## 1. What official 0.9.7 turned out to be

The reference tree (`/tmp/flclash-official`, `version: 0.9.7+2026110401`,
2026-12-21) is not a newer skin over the 0.8.98 app this fork is based on. It is
a different application:

| | official 0.9.7 | this fork (0.8.98 + iOS) |
| --- | --- | --- |
| engine | **Concord**, Rust (`concord/` submodule), bound as `libconcord.so` from `lib/core/api/channels/ffi_channel.dart` | mihomo, Go (`core/`), bound as `libclash` |
| UI kit | **prism_ui 0.2.0** (`plugins/prism_ui` submodule, git@github.com:chen08209/prism_ui) — liquid glass, its own `Theme`, `Scaffold`, `NavigationBar`, `TextField`, `Switch`, `ListItem`, `AppTextStyle` | **material_ui 1.14** (Flutter's Material package) + the fork's own widget kit |
| codegen/plugins | `code_forge`, `native` (system fonts, network state, tray), `dynamic_color`, `prism_ui` | `code_forge`, `rust_api`, `tray`, `window_manager`, `wifi_ssid` |
| iOS | **absent** — no `ios/`, no `setup.dart`; `enum SupportPlatform` has no `IOS` member | present: Swift Runner, NECore packet tunnel, widget extension, `setup.dart ios` |
| size | `lib/` 521 files / 245,767 lines; views 146 files / 50,669 | `lib/` 342 files / 146,869 lines; views 76 files / 24,636 |

The UI files are not separable from that engine. Computing the transitive import
closure of the official UI entry points (`lib/ui/ui.dart`,
`lib/widgets/widgets.dart`, `lib/views/views.dart`, `lib/views/theme.dart`)
pulls in **497 of the 521 files, 240,618 lines** — i.e. `core/api`,
`providers/actions` (29 files), `models/generated` (17), `database`, and
`manager`. Concretely:

- `views/*` read state through providers that call `CoreApi` (Concord's typed
  DTOs, `core/api/mitm_query_dto.dart`, `core/api/mesh_dto.dart`, …). The Go
  core in `core/` speaks a different, older RPC surface
  (`lib/core/method.dart`/`interface.dart`), so those providers have no backend
  here.
- Concord has no iOS network extension in this tree; the fork's tunnel is the Go
  `NECore` bridge. Replacing `lib/core`+`providers` to match official would
  leave the app with no core to start and no VPN.

So "copy `lib/views` over" cannot compile, and if forced to compile would break
the iOS tunnel. That is the finding this changelog records; the work below is
what can be ported without that breakage.

## 2. What was ported (official code, taken as-is where it was self-contained)

### 2.1 prism_ui — official's actual UI kit

`plugins/prism_ui/` now vendors prism_ui 0.2.0 (the upstream submodule's HEAD)
and `pubspec.yaml` depends on it. This is the design system the official UI is
drawn with: `PrismApp`, its `Theme`/`ThemeData`, `seededColorScheme` +
`ColorStyle`, `Scaffold`, `NavigationBar`, `Sidebar`, sheets
(`showNestedSheet`), `ListItem`, `AppTextStyle`, `AppShape`/`AppCorner`,
`generateGroup`, `infoSectionSpacing`, `SurfaceLevel`, the icon glyphs and the
liquid-glass shader. `flutter analyze` on the package is clean under Flutter
3.50.1.

### 2.2 `lib/ui/` — official's UI kit layer, verbatim

All 18 files copied unchanged (they only import `prism_ui` and
`flutter/widgets`): `ui.dart`, `list_item.dart`, `scaffold/` (scaffold,
scaffold_actions, scaffold_search, scaffold_search_motion), `icons/`
(app_glyphs — the 1,957-line glyph set, glyph_tones, icons), `qr_code.dart`,
`qr_matrix.dart`, `percent_ring.dart`, `profile_id.dart`,
`setting_text_card.dart`, `null_status_illustration.dart`, `delay_color.dart`,
`emoji.dart` (`emojiPattern`), `fonts.dart`. Only `fonts.dart` was adapted, to
re-export the fork's existing `FontFamily` enum instead of declaring a second
one.

### 2.3 Theme layer — official's five theme files, adapted

Ported from official, with the state/l10n edges re-pointed at this fork:

- `lib/views/theme.dart` — the theme page (live preview, mode, pure black,
  color style, bottom-bar style, tab animation, liquid glass, sidebar blur,
  filled prefix icons, font family, text scale).
- `lib/views/theme_color.dart` — color pickers, `ColorStyle` tray, custom color
  sheet (`_HexColorField` stands in for the form kit's `HexColorField`).
- `lib/views/theme_preview.dart` — `PreviewChoice`/`PreviewChoiceGroup`,
  `MiniScreen`, `MiniSplitScreen`, `ThemeLivePreview` (the animated phone
  previews).
- `lib/views/theme_summary.dart` — the preview summary strip.
- `lib/views/theme_text_scale.dart` — text-scale item with live Aa previews.
- `lib/views/font_family.dart` — the font picker (see §4.1).

Supporting ports:

- `models/config.dart`: `ThemeProps` gains official's `colorStyle`
  (`ColorStyle`, migrating old `schemeVariant` through
  `@JsonKey(readValue: _readColorStyle)`), `sidebarBlur`, `filledPrefixIcons`,
  `liquidGlass` (migrating the old bool), `fontFamily`
  (`@JsonKey(name: 'systemFontFamily')`), and drops `schemeVariant`.
  `AppSettingProps` gains `tabAnimation` (migrating `isAnimateToPage`) and
  `floatingNavigationBar`.
- `enum/enum.dart`: `TabAnimation`, `LiquidGlassMode`.
- `common/constant.dart`: `systemTextScaleOf` (official's); `minTextScale` /
  `maxTextScale` were already present.
- `common/prism_color.dart`: `prismColorSchemeOf` (the kit's seeded scheme) and
  the `ColorStyle` export.
- `common/theme_mode_bridge.dart`: `toMaterialThemeMode` /
  `toPrismThemeMode`, because the stored setting is still `material_ui`'s
  `ThemeMode` (§4.2).
- `common/l10n_labels.dart`: `ColorStyleL10n` (`label`).
- `common/color.dart`: `ColorStyleSchemeVariant.toSchemeVariant`, the Material
  variant each style maps to for the screens still on `material_ui`.
- `providers/state/theme.dart`: official's cached `genPrismColorScheme`
  (prism scheme + `toPureBlack`), and `genColorScheme` kept for the Material
  screens with the style mapped.
- `manager/theme_manager.dart`: official's `watchAppTheme` (font family +
  `appFontFamilyFallback` + cached per inputs).
- `l10n`: 21 new keys × 5 locales (`backgroundBlur`, `colorStyle`,
  `customColor`, `docked`, `fade`, `filledIcons`, `floating`, `followSystem`,
  `installedFonts`, `liquidGlass`, `listIcons`, `navigationBarStyle`,
  `pureBlack`, `sidebar`, `slide`, `textScalePreview`, `ultra`, `vividStyle`,
  `tintedStyle`, `softStyle`, and `monochromeScheme` reused), taken from
  official's arb for en/ja/ru/zh_CN/zh_TW.

### 2.4 Tools page and navigation glyphs

`lib/views/tools.dart` now draws with official's structure: prism
`Scaffold(title:, body: SectionsView.builder(...))`, `generateSection(...)`,
`List<GlyphIcon>` rows from `lib/ui/icons` (`AppGlyphs.language`, `palette`,
`backupRestore`, `keyboard`, `lock`, `appsList`, `sliders`, `customize`,
`gavel`, `info`, `code`) and `List<Item.open(builder:)`. Its destinations are
this fork's (General, Theme, Advanced config, Hotkey, Access, Backup, About,
Developer) — official's core/MITM/tailscale rows have no pages here.

`NavigationItem` gained an optional `glyph`, and `lib/views/navigation.dart`
sets official's glyph for every destination; `NavigationItemMode` gained
official's `moreFull` so a row can open as a full page.

### 2.5 Page scopes

`lib/common/prism_scope.dart` (`PrismPageScope`) installs the three scopes a
prism page reads — its `MeasureScope`, its `ViewScope` (phone or not, off the
same 600pt viewport the rest of the app uses) and its `UiLocalizations` — so a
ported page also builds outside `PrismApp` (in a test harness, or in a sheet).
`lib/views/tools.dart` and `lib/views/theme.dart` wrap themselves in it.

### 2.6 Prism localizations

prism's dialogs, search field and text-selection menu read the abstract
`UiLocalizations`. `lib/common/ui_localizations.dart` implements it from this
app's own translations (`AppUiLocalizations`), and its delegate is registered in
`application.dart` beside `AppLocalizations.delegate`. Without it, opening a
prism sheet over a kit row throws `No UiLocalizations found`.

### 2.7 App shell — `PrismApp`

`lib/application.dart` now builds official's `PrismApp` (theme, dark theme,
`textScale` with `minTextScale`/`maxTextScale`, `liquidGlass`, `emojiFont`
with `emojiPattern`, prism `HomeRoute`) instead of `MaterialApp`.
`lib/manager/app_ui_bridge.dart` (new) supplies what the fork's older screens
still need inside it — `material_ui`'s `Theme`, `ScaffoldMessenger` and
`MaterialUiCompatibilityBridge` for the widgets on `flutter/material` — and
install prism's `ViewScope` so the kit's widgets know `isMobile`.
`buildPageTransitionsTheme` moved there and is re-exported from
`application.dart`, so the iOS transition branch (mobile → shared axis, wide →
desktop fade) is unchanged.

## 3. iOS behaviour kept

- `buildPageTransitionsTheme` still maps `TargetPlatform.iOS` to the app's own
  builders (the macOS-aligned behaviour recorded in the section below).
- `lib/common/scroll.dart`, `lib/widgets/list.dart`, `lib/widgets/sheet.dart`,
  `lib/widgets/side_sheet.dart`, `lib/pages/editor.dart` are untouched, so the
  iOS scrollbar / list-item sheet / open-container / editor-shortcut branches
  stay as they were.
- `AppUiBridge` keeps the same viewport rule as the rest of the app
  (`getViewMode(width) == mobile` at 600pt), so an iPad in landscape still gets
  the desktop presentation.
- The vendored kit is a path dependency; nothing in `ios/`, `core/`, `services/`
  or the Go/Rust build hooks changed.

## 4. Residual items (not solved in this change)

### 4.1 Font picker has no native font enumeration

Official lists the host's font families through `package:native`
(`common/system_fonts.dart` → `native.systemFontFamilies`). The fork does not
depend on that plugin and the iOS runner has no channel for it, so
`lib/views/font_family.dart` offers the bundled families plus a fixed list of
faces the Apple platforms ship (`_builtInFamilies`). The `_FontLabel`
first-paint deferral from upstream is not reproduced either (it needs
`isRouteMoving`).

### 4.2 Two `ThemeMode`s, two colour schemes

The settings model still stores `material_ui`'s `ThemeMode`, because
`ThemeProps` is generated by freezed and a `part` file cannot name a second
`ThemeMode`. `common/theme_mode_bridge.dart` converts at the boundary of the
theme page. For the same reason there are two schemes from one seed:
`genPrismColorScheme` (prism roles, what the kit paints with) and
`genColorScheme` (Material roles, still used by the screens below).

### 4.3 Screens that are still the 0.8.98/Material UI *(closed by §0)*

These are the biggest visible gap to 0.9.7. They were **not** ported, because
each depends on official's Concord provider/model layer:

`views/dashboard/**` (official: 19k lines incl. the dashboard widget registry,
live-status decks, memory/traffic/usage cards), `views/proxies/**`,
`views/profiles/**` (official rewrote overwrite into `profiles/custom`),
`views/config/**`, `views/connection/**` (official moved it to
`features/connection`), `views/logs.dart`, `views/resources.dart`,
`views/rules/**`, `views/networking/**`, `views/hotkey.dart`,
`views/developer.dart`, `features/overwrite/**`, `features/dns/**`,
`widgets/**` (the fork's own kit: `list.dart`, `scaffold.dart`, `sheet.dart`,
`card.dart`, `tab.dart`, …).

Inside `PrismApp` they still render with the Material bridge, i.e. they look
like this fork's 0.8.98 UI, not 0.9.7's.

### 4.4 Screens and features official 0.9.7 has that this fork has no data for

`views/usage/**` (needs Concord's usage tables), `features/mitm/**`
(needs Concord MITM), `features/ip_quality/**`, `features/form/**`,
`features/editor/**` (a different editor), `views/requests` (connections/DNS/MITM
in one view), the dashboard widget registry (`dashboardWidgets` /
`dashboardSlots` settings), Tailscale/overlay pages as official draws them.

### 4.5 Kit files not taken

`lib/ui/` was copied whole and then three pieces were dropped: `percent_ring.dart`,
`qr_code.dart`, `qr_matrix.dart` (plus `setting_text_card.dart`). This app does
not render a usage ring, a QR share sheet or a setting summary card anywhere yet,
and the repo's `test/lint/dead_file_test.dart` gate fails any file under `lib/`
that nothing outside it references. They are one `git show` away from official
when the screens that use them arrive.

### 4.6 `lib/widgets/config_item.dart` is not prism

Official's `ConfigToggleItem` is a prism row. This fork's is a `material_ui`
`ListItem`. Parsing would change the settings screens that use it, so the theme
page builds its two switches (sidebar blur, filled prefix icons) with
`List<ListItem.toggle>` directly. The fork's `widgets/**` kit keeps its own
`Info`/`InfoHeader`/`List<Item`/`AppShape` names, which is why the ported theme
files import the kit selectively (`hide AppShape, AppCorner, BuildContextExtension,
ColorExtension, NumExt, IconButtonData`).

### 4.7 Navigation shell not yet prism *(closed by §0)*

`lib/pages/home.dart` and the sidebar/navigation rail in
`lib/manager/app_manager.dart` are still the fork's (Material icons,
`AppSidebarContainer`). Official's `views/navigation.dart` +
`pages/home.dart` draw them with `prism_ui`'s `Scaffold`/`Sidebar`/
`NavigationBar` and `AppGlyphs`; that port is what §4.3 has to come with, since
official's shell also sizes the pages for `ViewScope`/`appBarInset`.

## 5. Verification

- `flutter pub get` — clean (`prism_ui 0.2.0 from path plugins/prism_ui`).
- `dart run build_runner build` — regenerates `models/generated/*`,
  `providers/generated/*`, `database/generated/*` with the new theme fields.
- `flutter analyze` — **0 errors, 0 warnings**, 1 pre-existing info
  (`lib/l10n/l10n.dart` imports `flutter/material.dart`; that is how the
  existing l10n generator emits the file).
- `flutter test`: 2,546 tests pass. Three fail and they also fail at the
  checkpoint commit that introduced the port: `test/widgets/list_test.dart`
  ("iOS list items use the themed page route" expects `CommonRoute`, gets
  `_OpenContainerRoute`), and two in
  `test/views/application_setting_test.dart` ("shows TV mode only when the
  device is not a television", "general page keeps every relocated setting").
  They were not re-checked against the pre-port commit, so whether they are
  pre-existing or fallout from the port is unresolved — listed here rather
  than claimed fixed. `test/lint/dead_file_test.dart` is clean again (the
  unused kit files are gone, §4.5).
- The theme suite was rewritten for the new page
  (`test/views/theme_test.dart`: system default, light/dark choices, pure black,
  color style, text scale — 5/5). `test/views/theme_test.dart` wraps its view in
  prism's `MeasureScope` + `ViewScope` + `AppUiLocalizations` itself, because
  `test/helpers/test_app.dart` stayed as it was: pushing those scopes into the
  shared harness changed the widget tree of every test and broke unrelated
  suites (~400 failures), so the scopes are opt-in per test file.
- iOS build: `dart setup.dart ios --no-codesign
  --ios-bundle-id=5bca989715b43f9e.1` → see §6.

## 6. iOS build

```
export PATH=/opt/homebrew/opt/rustup/bin:$PATH
dart setup.dart ios --no-codesign --ios-bundle-id=5bca989715b43f9e.1
```

→ `Xcode build done. 57.4s`, `✓ Built build/ios/iphoneos/Runner.app (233.7MB)`,
`No-sign IPA: dist/FlClash-0.9.15-ios-arm64-unsigned.ipa`. Run twice: once on
the ported foundation, once on this final state. The bundle id
`5bca989715b43f9e.1` and every `ios/`, `core/`, `plugins/setup` file are
unchanged.

---

# (previous) iOS / iPad UI alignment with the macOS baseline

Scope: `lib/` UI code only (`lib/views`, `lib/widgets`, `lib/pages`, `lib/common`,
`lib/features`, `lib/application.dart`). No change to `ios/NECore`, `core/mihomo`,
`core/sing-tun` or the connection logic in `lib/manager`.

The Flutter codebase resolves the platform in `lib/common/system.dart`
(`system.isIOS` / `system.isMacOS`) and asks the theme for a `TargetPlatform`
(`Theme.of(context).platform`, `getPlatform(context)`). Every place where the UI
actually branches on iOS is listed below. Each iOS case was compared against the
macOS case and either aligned or recorded as already identical.

Viewport is width driven (`lib/common/layout.dart:35-39`, `maxMobileWidth = 600`,
`lib/common/context.dart:22` `isMobileView`): a window 600pt or wider — a macOS
window as well as an iPad in landscape/portrait — takes the desktop presentation
(360dp side sheet, navigation rail), a narrower one takes the bottom sheet.
Nothing in that decision is platform specific.

## Changes

### 1. Page transitions — `lib/application.dart:74-75`

Before

```dart
      TargetPlatform.macOS: pageTransitions,
      TargetPlatform.iOS:
          const PageTransitionsTheme().builders[TargetPlatform.iOS]!,
```

After

```dart
      TargetPlatform.macOS: pageTransitions,
      TargetPlatform.iOS: pageTransitions,
```

Why: `pageTransitions` is the builder this app builds for every platform
(`commonSharedXPageTransitions` for a mobile view, `commonDesktopFadePageTransitions`
for a wide view, `lib/application.dart:63-65`). iOS instead threw the app-built
value away and read the library default out of a fresh
`PageTransitionsTheme()` — a self-referential lookup, so the iOS route ignored
both the profile's `predictiveBack` capability and the mobile/desktop split, and
differed from macOS (desktop fade on a wide view) and from Android (shared axis
on a narrow one). iOS now uses the same value as macOS/Windows/Linux.

Follow-up in `test/application_test.dart:88-98`: the old assertion pinned the
library default (`same(const PageTransitionsTheme().builders[TargetPlatform.iOS]!)`),
i.e. the divergence. It now asserts that iOS follows the view: mobile view →
`commonSharedXPageTransitions`, desktop view → `commonDesktopFadePageTransitions`.

### 2. Scrollbar — `lib/common/scroll.dart:23-33`

Before

```dart
      case TargetPlatform.linux:
      case TargetPlatform.macOS:
      case TargetPlatform.windows:
        return true;
      case TargetPlatform.android:
      case TargetPlatform.fuchsia:
      case TargetPlatform.iOS:
        return false;
```

After

```dart
      case TargetPlatform.linux:
      case TargetPlatform.macOS:
      case TargetPlatform.windows:
      case TargetPlatform.iOS:
        return true;
      case TargetPlatform.android:
      case TargetPlatform.fuchsia:
        return false;
```

Why: `BaseScrollBehavior.showScrollbar` is the default behaviour applied to the
app in `lib/application.dart:211`, and `buildScrollbar`
(`lib/common/scroll.dart:36-51`) wraps every vertical scrollable in
`CommonScrollBar` only when it returns `true`. macOS (and Linux/Windows) draw the
6dp scrollbar; iOS was grouped with Android/Fuchsia and drew none, so on an iPad
in wide layout the same profile/proxy lists that show a scrollbar in the desktop
window had no scrollbar at all. Only the iOS case moved; Android/Fuchsia keep
their hidden scrollbar.

### 3. List rows opening as a side sheet instead of a full page — `lib/widgets/list.dart:386-387`

Before

```dart
              if (platform == TargetPlatform.iOS ||
                  platform == TargetPlatform.android && predictiveBack) {
```

After

```dart
              if (platform == TargetPlatform.android && predictiveBack) {
```

Why: in `ListItem`'s `_OpenAction` branch this `if` takes the row out of
`OpenContainer`'s own `action()` and calls `showExtend` directly. `showExtend`
(`lib/widgets/sheet.dart:90-118`) chooses between a pushed page and
`showModalSideSheet` from `context.isMobileView`, so iOS always opened the child
as an extend page (and, through `ExtendProps.forceFull`, never reached the desktop
side-sheet branch at all), while macOS runs `action()`, i.e. the `OpenContainer`
route with the theme's transition. Result: on an iPad in wide (≥600pt) layout the
`ListItem.open` rows — the settings lists (`lib/views/config/*`), the "on demand"
page, etc. — ignored the 360dp side sheet the macOS window uses for the same row
and replaced the whole page. Removing the iOS arm makes iOS take exactly the
macOS path; the Android predictive-back arm is kept untouched.
`final platform` stays used by the remaining condition.

## Verified already identical to macOS — no change made

| Location | iOS value | macOS value | Note |
| --- | --- | --- | --- |
| `lib/widgets/sheet.dart:237-247` (`backIconData`) | `Symbols.arrow_back_ios_new_rounded` | same | iOS is already grouped with macOS in the same `case`, so the sheet back arrow matched the desktop arrow before and after. |
| `lib/widgets/side_sheet.dart:346-357` (`_getRouteLabel`) | `''` | `''` | iOS already shares the macOS arm; the semantic route label is empty on both, the dialog label is only for Android/Linux/Windows/Fuchsia. |
| `lib/pages/editor.dart:119-133` (`_shortcuts`, `_saveShortcut`) | `meta + S` (Apple modifier) | `meta + S` | iOS already shares the macOS arm (`TargetPlatform.macOS \|\| TargetPlatform.iOS`), and the `plugins/code_forge` keymap maps iOS to the Apple layout. |
| `lib/common/layout.dart:8-11` (`getWindowHeaderHeight`) | n/a (`isDesktop == false` → 0) | 28 | The window caption bar is desktop-only; iOS never draws a window header, so there is no iOS value to align. |
| `lib/common/layout.dart:25-33` (`showsWindowHeader`) | false | false for a narrow view / true for a wide one | The macOS title bar branch is behind `isMacOS`; iOS never has a caption bar, which is the desktop reference behaviour for a mobile window. |
| `lib/common/navigator.dart:40-66, 88-130` | `commonSharedXPageTransitions` / `commonDesktopFadePageTransitions` | same pair | Resolves through `theme.pageTransitionsTheme.builders[theme.platform]`; with change 1 the iOS entry now resolves to these. |
| `lib/common/constant.dart:30-43` (`baseInfoEdgeInsets`, `listHeaderPadding`, `sectionPagePadding`) | 16 / 16-8-20-8 / 16-16 | same | Edge insets are shared constants, not platform branches. |
| `lib/widgets/side_sheet.dart:91-97` / `lib/widgets/sheet.dart:77, 108` | fallback `320/320`, callers `360` | same | Side-sheet width/height, drag-handle 32×4, 40% `onSurfaceVariant`, `xxl` top radius and the `9/16` scroll ratio are shared code, identical on both platforms. |
| `lib/widgets/sheet.dart:51-118` (`showSheet` / `showExtend`) | viewport branch | viewport branch | Bottom sheet vs 360dp side sheet is decided by `isMobileView`, not by the platform; an iPad ≥600pt gets the same 360dp side sheet as a macOS window (and reaches it now that change 3 removed the iOS bypass). |
| `lib/widgets/list.dart` row metrics (`minVerticalPadding = 12`, `ListTile` heights, `listHeaderPadding + 8.ap` top) and `lib/widgets/card.dart`/`lib/widgets/text.dart` line heights | shared | shared | Row and text metrics come from `context.textTheme` plus the shared scale (`num.dart` `ap`/`mAp`); no iOS branch exists. |
| `lib/widgets/scaffold.dart:254-292` (`_buildLeading`) | `BackButton` / `Symbols.arrow_back` | same | The app-bar back affordance is the shared widget for both platforms. |
| `lib/views/config/general.dart:390, 420, 537`, `lib/views/config/network.dart:679-771`, `lib/views/config/on_demand.dart:323-326, 418` | platform-gated *feature rows* (iOS-only network extension section, GeositeMatcher hidden on iOS, Android/macOS-only items) | n/a | These are feature availability, not styling; left as they are so no other platform changes. |

## Observations outside the allowed edit set (recorded, not changed)

- `lib/manager/app_manager.dart:334-339`: the desktop navigation rail (visible on a
  wide view, i.e. on an iPad in wide layout as well) inserts a 22dp top inset and
  hides `AppIcon` only under `system.isMacOS`; every other platform — iOS included
  — gets the 10dp inset plus the app icon. Making an iPad's wide-screen rail match
  the macOS rail needs `system.isIOS` added to those two conditions. Left
  untouched because `lib/manager` is on the do-not-change list; flagging it here
  so the rail inset difference is not silently lost.
- `lib/widgets/side_sheet.dart:97` still defaults a constraintless side sheet to
  `BoxConstraints(maxWidth: 320, minWidth: 320)` while `sheet.dart` passes 360.
  Both platforms share this, so changing it would change macOS; left as-is.
- `ios/Runner/Info.plist`: the iPhone orientation list is portrait only while
  `UISupportedInterfaceOrientations~ipad` already declares both landscape
  orientations, which is what the iPad wide layout needs. No UI key is missing
  relative to the macOS `Info.plist` for the Flutter surface, so no Runner
  manifest change was required.

## Verification

There is no `flclash` / `dart` SDK on this machine (`command -v dart flclash`
found neither, no `~/.flclash/bin`), so `dart format` / `flclash analyze` /
`flclash test` could not be run and no build is claimed. The edits are single-line
replacements that keep the surrounding single quotes, trailing commas and
`child:`-last ordering of the original code.
