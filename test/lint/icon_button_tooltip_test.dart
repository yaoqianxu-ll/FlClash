import 'dart:io';

import 'package:test/test.dart';

/// This button used to carry its label on an enclosing [Tooltip] and was
/// exempted from the rule below. The enclosing Tooltip is gone and the button
/// now owns its tooltip, so the exemption was dropped and the button is
/// labelled by the general rule like every other one.
const _formerlyExempted = 'lib/views/dashboard/widgets/core_status_button.dart';

final _iconButton = RegExp(
  r'\bIconButton(?:\.(?:filled|filledTonal|outlined))?\(',
);

Iterable<File> _dartFilesIn(String root) sync* {
  final directory = Directory(root);
  if (!directory.existsSync()) {
    fail('$root no longer exists; update this test.');
  }
  for (final entity in directory.listSync(recursive: true)) {
    final path = entity.path.replaceAll('\\', '/');
    if (entity is File &&
        path.endsWith('.dart') &&
        !path.endsWith('.g.dart') &&
        !path.endsWith('.freezed.dart') &&
        !path.contains('/generated/')) {
      yield entity;
    }
  }
}

String _arguments(String source, int start) {
  var depth = 1;
  var index = start;
  while (index < source.length && depth > 0) {
    if (source[index] == '(') depth++;
    if (source[index] == ')') depth--;
    index++;
  }
  return source.substring(start, index - 1);
}

void main() {
  test('every icon-only IconButton carries a tooltip', () {
    final unlabelled = <String>[];

    for (final file in _dartFilesIn('lib')) {
      final source = file.readAsStringSync();

      for (final match in _iconButton.allMatches(source)) {
        final arguments = _arguments(source, match.end);
        if (RegExp(r'\btooltip\s*:').hasMatch(arguments)) continue;
        // An icon slot holding text is already its own visible label.
        if (RegExp(r'icon:\s*Text\(').hasMatch(arguments)) continue;

        final line = '\n'.allMatches(source.substring(0, match.start)).length;
        unlabelled.add(
          '${file.path}:${line + 1} — an icon has no accessible name, so '
          'TalkBack and VoiceOver announce nothing and the desktop build shows '
          'no hover hint.',
        );
      }
    }

    expect(unlabelled, isEmpty, reason: unlabelled.join('\n'));
  });

  test('the formerly exempted button carries its own tooltip now', () {
    final source = File(_formerlyExempted).readAsStringSync();
    final matches = _iconButton.allMatches(source).toList();

    expect(
      matches,
      isNotEmpty,
      reason: '$_formerlyExempted no longer declares an IconButton; the '
          'labelling check below would pass vacuously.',
    );
    for (final match in matches) {
      expect(
        RegExp(
          r'\btooltip\s*:',
        ).hasMatch(_arguments(source, match.end)),
        isTrue,
        reason:
            '$_formerlyExempted was exempted from the tooltip rule because an '
            'enclosing Tooltip labelled it. That wrapper is gone, so the '
            'button has to carry its own tooltip.',
      );
    }
  });
}
