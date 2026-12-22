import 'package:flutter_test/flutter_test.dart';
import 'package:proxypin/analysis/response_diff.dart';

void main() {
  test('相同内容没有差异', () {
    var diff = JsonComparator.compare({'a': 1, 'b': [1, 2]}, {'a': 1, 'b': [1, 2]});
    expect(diff.isEmpty, isTrue);
  });

  test('新增、删除、改值都带完整路径', () {
    var diff = JsonComparator.compare({'id': 1, 'name': 'a'}, {'id': 2, 'email': 'x'});

    var entries = {for (var entry in diff.entries) '${entry.path}:${entry.kindName}'};
    expect(entries, containsAll([r'$.id:valueChanged', r'$.name:removed', r'$.email:added']));
  });

  test('数组按下标比较, 多出来的元素算新增/删除', () {
    var diff = JsonComparator.compare({
      'items': [1, 2, 3]
    }, {
      'items': [1, 9]
    });

    var entries = {for (var entry in diff.entries) '${entry.path}:${entry.kindName}'};
    expect(entries, containsAll([r'$.items[1]:valueChanged', r'$.items[2]:removed']));
  });

  test('类型改变单独标记, 不逐个字段展开', () {
    var diff = JsonComparator.compare({
      'a': {'b': 1}
    }, {
      'a': [1]
    });

    expect(diff.length, 1);
    expect(diff.entries.single.path, r'$.a');
    expect(diff.entries.single.kind, DiffKind.typeChanged);
  });

  test('保留修改前后的值, 方便看差异', () {
    var diff = JsonComparator.compare({'price': 10}, {'price': 12});
    expect(diff.entries.single.before, 10);
    expect(diff.entries.single.after, 12);
  });
}
