import 'package:material_ui/material_ui.dart';

/// Handles older replies that still include Markdown tables.
class CoachReply extends StatelessWidget {
  const CoachReply(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) {
    final lines = text
        .trim()
        .replaceFirst(RegExp(r'^\[\d{4}-\d\d-\d\dT[\d:.+Z-]+\]\s*'), '')
        .split('\n');
    final parts = <Widget>[];
    final bold = RegExp(r'\*\*(.+?)\*\*|__(.+?)__');
    TextSpan rich(String s) {
      final spans = <InlineSpan>[];
      int start = 0;
      for (final match in bold.allMatches(s)) {
        spans.add(TextSpan(text: s.substring(start, match.start)));
        spans.add(
          TextSpan(
            text: match[1] ?? match[2],
            style: const TextStyle(fontWeight: FontWeight.w900),
          ),
        );
        start = match.end;
      }
      spans.add(TextSpan(text: s.substring(start)));
      return TextSpan(children: spans);
    }

    bool table(String s) => s.trim().startsWith('|') && s.trim().endsWith('|');
    for (int i = 0; i < lines.length;) {
      final line = lines[i].trim();
      if (line.isEmpty) {
        i++;
        continue;
      }
      if (table(line)) {
        final rows = <List<String>>[];
        while (i < lines.length && table(lines[i])) {
          final cells = lines[i++]
              .trim()
              .split('|')
              .map((v) => v.trim())
              .where((v) => v.isNotEmpty)
              .toList();
          if (cells.isNotEmpty &&
              !cells.every((v) => RegExp(r'^:?-+:?$').hasMatch(v))) {
            rows.add(cells);
          }
        }
        if (rows.isNotEmpty) {
          parts.add(
            Container(
              decoration: BoxDecoration(
                color: const Color(0xffeff7ef),
                borderRadius: BorderRadius.circular(12),
              ),
              padding: const EdgeInsets.all(10),
              child: Column(
                children: [
                  for (final row in rows)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final cell in row)
                            Expanded(
                              child: Text.rich(
                                rich(cell),
                                style: TextStyle(
                                  fontWeight: row == rows.first
                                      ? FontWeight.w900
                                      : FontWeight.w600,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          );
        }
        continue;
      }
      final heading = line.startsWith('#');
      final clean = line
          .replaceFirst(RegExp(r'^#{1,6}\s*'), '')
          .replaceFirst(RegExp(r'^[-*]\s+'), '• ');
      parts.add(
        Text.rich(
          rich(clean),
          style: TextStyle(
            fontSize: 15,
            height: 1.42,
            fontWeight: heading ? FontWeight.w900 : FontWeight.w600,
          ),
        ),
      );
      i++;
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (int i = 0; i < parts.length; i++)
          Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : 8),
            child: parts[i],
          ),
      ],
    );
  }
}
