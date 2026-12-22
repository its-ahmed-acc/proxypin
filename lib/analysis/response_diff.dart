/// 两次响应之间的差异类型。
enum DiffKind { added, removed, typeChanged, valueChanged }

class DiffEntry {
  final String path;
  final DiffKind kind;
  final Object? before;
  final Object? after;

  const DiffEntry(this.path, this.kind, {this.before, this.after});

  String get kindName => kind.name;

  @override
  String toString() => '$path: ${kind.name}';
}

class JsonDiff {
  final List<DiffEntry> entries;

  const JsonDiff(this.entries);

  bool get isEmpty => entries.isEmpty;

  int get length => entries.length;
}

/// 逐路径比较两个 JSON，路径写成 $.items[0].id 这种形式。
class JsonComparator {
  static JsonDiff compare(Object? before, Object? after) {
    var entries = <DiffEntry>[];
    _compare(r'$', before, after, entries);
    return JsonDiff(entries);
  }

  static void _compare(String path, Object? before, Object? after, List<DiffEntry> out) {
    if (before is Map && after is Map) {
      var keys = <String>{
        ...before.keys.map((key) => '$key'),
        ...after.keys.map((key) => '$key'),
      }.toList()
        ..sort();

      for (var key in keys) {
        var inBefore = before.containsKey(key);
        var inAfter = after.containsKey(key);
        var childPath = '$path.$key';
        if (inBefore && !inAfter) {
          out.add(DiffEntry(childPath, DiffKind.removed, before: before[key]));
        } else if (!inBefore && inAfter) {
          out.add(DiffEntry(childPath, DiffKind.added, after: after[key]));
        } else {
          _compare(childPath, before[key], after[key], out);
        }
      }
      return;
    }

    if (before is List && after is List) {
      var longest = before.length > after.length ? before.length : after.length;
      for (var index = 0; index < longest; index++) {
        var childPath = '$path[$index]';
        if (index >= before.length) {
          out.add(DiffEntry(childPath, DiffKind.added, after: after[index]));
        } else if (index >= after.length) {
          out.add(DiffEntry(childPath, DiffKind.removed, before: before[index]));
        } else {
          _compare(childPath, before[index], after[index], out);
        }
      }
      return;
    }

    var beforeIsContainer = before is Map || before is List;
    var afterIsContainer = after is Map || after is List;
    if (beforeIsContainer || afterIsContainer) {
      if (before.runtimeType != after.runtimeType) {
        out.add(DiffEntry(path, DiffKind.typeChanged, before: before, after: after));
        return;
      }
    }

    if (before != after) {
      out.add(DiffEntry(path, DiffKind.valueChanged, before: before, after: after));
    }
  }
}
