import 'package:flutter_test/flutter_test.dart';
import 'package:proxypin/analysis/json_shape.dart';

void main() {
  group('infer', () {
    test('对象字段和嵌套对象', () {
      var shape = JsonShapeInferrer.infer({
        'id': 1,
        'name': 'ahmed',
        'profile': {'city': 'cairo'},
        'tags': ['a', 'b'],
      });

      expect(shape, isA<ObjectShape>());
      var object = shape as ObjectShape;
      expect(object.fields.keys, containsAll(['id', 'name', 'profile', 'tags']));
      expect(object.fields['profile']!.shape, isA<ObjectShape>());
      expect(object.fields['tags']!.shape, isA<ArrayShape>());
    });

    test('null 被当成一种可能的类型', () {
      var shape = JsonShapeInferrer.infer(null);
      expect(shape, isA<ScalarShape>());
      expect((shape as ScalarShape).kinds, {JsonKind.nullValue});
    });
  });

  group('merge', () {
    test('两次响应合并后能区分必填和可选字段', () {
      var first = JsonShapeInferrer.infer({'id': 1, 'email': 'a@b.c'});
      var second = JsonShapeInferrer.infer({'id': 2});

      var merged = JsonShapeInferrer.merge(first, second) as ObjectShape;

      expect(merged.samples, 2);
      expect(merged.fields['id']!.optional, isFalse);
      expect(merged.fields['email']!.optional, isTrue);
      expect(merged.fields['email']!.presentCount, 1);
    });

    test('字段类型冲突时保留两种可能', () {
      var a = JsonShapeInferrer.infer({'value': 1});
      var b = JsonShapeInferrer.infer({'value': 'one'});

      var merged = JsonShapeInferrer.merge(a, b) as ObjectShape;
      var value = merged.fields['value']!.shape as ScalarShape;

      expect(value.kinds, {JsonKind.number, JsonKind.string});
    });

    test('数组元素类型合并, 长度取区间', () {
      var a = JsonShapeInferrer.infer([1, 2, 3]);
      var b = JsonShapeInferrer.infer([4]);

      var merged = JsonShapeInferrer.merge(a, b) as ArrayShape;

      expect(merged.minLength, 1);
      expect(merged.maxLength, 3);
      expect((merged.element! as ScalarShape).kinds, {JsonKind.number});
    });

    test('对象和数组合并退化成 mixed, 不假装成一种', () {
      var object = JsonShapeInferrer.infer({'a': 1});
      var array = JsonShapeInferrer.infer([1]);

      var merged = JsonShapeInferrer.merge(object, array) as ScalarShape;
      expect(merged.kinds, {JsonKind.object, JsonKind.array});
    });
  });

  group('describe', () {
    test('导出结构带 required 标记', () {
      var merged = JsonShapeInferrer.merge(
        JsonShapeInferrer.infer({'id': 1, 'email': 'a@b.c'}),
        JsonShapeInferrer.infer({'id': 2}),
      );

      var described = JsonShapeInferrer.describe(merged);
      var fields = described['fields'] as Map<String, Object?>;

      expect((fields['id'] as Map<String, Object?>)['required'], isTrue);
      expect((fields['email'] as Map<String, Object?>)['required'], isFalse);
    });
  });
}
