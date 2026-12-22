import 'package:flutter/material.dart';
import 'package:proxypin/analysis/response_diff.dart';

/// 两条响应的差异列表。
class DiffView extends StatelessWidget {
  final JsonDiff diff;

  const DiffView({super.key, required this.diff});

  @override
  Widget build(BuildContext context) {
    if (diff.isEmpty) {
      return const Padding(padding: EdgeInsets.all(16), child: Text('No differences'));
    }

    return ListView.separated(
      itemCount: diff.entries.length,
      separatorBuilder: (context, index) => const Divider(height: 1),
      itemBuilder: (context, index) {
        var entry = diff.entries[index];
        return ListTile(
          dense: true,
          title: Text(entry.path, style: const TextStyle(fontFamily: 'monospace', fontSize: 13)),
          subtitle: Text(_describe(entry)),
          trailing: Text(entry.kindName, style: TextStyle(color: _color(entry.kind), fontSize: 12)),
        );
      },
    );
  }

  static Color _color(DiffKind kind) {
    switch (kind) {
      case DiffKind.added:
        return Colors.green;
      case DiffKind.removed:
        return Colors.red;
      case DiffKind.typeChanged:
        return Colors.orange;
      case DiffKind.valueChanged:
        return Colors.blue;
    }
  }

  static String _describe(DiffEntry entry) {
    var before = _short(entry.before);
    var after = _short(entry.after);
    switch (entry.kind) {
      case DiffKind.added:
        return 'added: $after';
      case DiffKind.removed:
        return 'removed: $before';
      case DiffKind.typeChanged:
        return '$before -> $after';
      case DiffKind.valueChanged:
        return '$before -> $after';
    }
  }

  static String _short(Object? value) {
    if (value == null) {
      return 'null';
    }
    var text = value.toString();
    if (text.length <= 60) {
      return text;
    }
    return '${text.substring(0, 57)}...';
  }
}
