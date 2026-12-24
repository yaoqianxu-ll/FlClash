# iOS / iPad UI alignment with the macOS baseline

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
