import 'dart:math' as math;

/// JSON 里一个值可能出现的类型。
enum JsonKind { object, array, string, number, boolean, nullValue }

/// 从若干样本里推断出来的结构。
class JsonShape {
  /// 参与合并的样本数
  final int samples;

  const JsonShape(this.samples);
}

class ScalarShape extends JsonShape {
  final Set<JsonKind> kinds;

  ScalarShape(this.kinds, int samples) : super(samples);
}

class ArrayShape extends JsonShape {
  final JsonShape? element;
  final int minLength;
  final int maxLength;

  ArrayShape(this.element, this.minLength, this.maxLength, int samples) : super(samples);
}

class FieldShape {
  final JsonShape shape;
  final int presentCount;
  final int samples;

  const FieldShape(this.shape, this.presentCount, this.samples);

  /// 有的样本里没有这个字段，就是可选字段
  bool get optional => presentCount < samples;
}

class ObjectShape extends JsonShape {
  final Map<String, FieldShape> fields;

  ObjectShape(this.fields, int samples) : super(samples);
}

/// 从 JSON 值推断结构，并把多个样本合并成一份。
///
/// 合并时会记住每个字段出现在多少样本里，所以能区分“一定有”和“有时有”，
/// 这正是看接口契约时最想知道的信息。
class JsonShapeInferrer {
  static JsonShape infer(Object? value) {
    if (value is Map) {
      var fields = <String, FieldShape>{};
      value.forEach((key, item) {
        fields['$key'] = FieldShape(infer(item), 1, 1);
      });
      return ObjectShape(fields, 1);
    }

    if (value is List) {
      JsonShape? element;
      for (var item in value) {
        var shape = infer(item);
        element = element == null ? shape : merge(element, shape);
      }
      return ArrayShape(element, value.length, value.length, 1);
    }

    return ScalarShape({kindOf(value)}, 1);
  }

  static JsonKind kindOf(Object? value) {
    if (value == null) {
      return JsonKind.nullValue;
    }
    if (value is String) {
      return JsonKind.string;
    }
    if (value is bool) {
      return JsonKind.boolean;
    }
    if (value is num) {
      return JsonKind.number;
    }
    if (value is Map) {
      return JsonKind.object;
    }
    if (value is List) {
      return JsonKind.array;
    }
    return JsonKind.string;
  }

  static JsonShape merge(JsonShape a, JsonShape b) {
    if (a is ScalarShape && b is ScalarShape) {
      return ScalarShape({...a.kinds, ...b.kinds}, a.samples + b.samples);
    }

    if (a is ObjectShape && b is ObjectShape) {
      var fields = <String, FieldShape>{};
      var total = a.samples + b.samples;
      var keys = <String>{...a.fields.keys, ...b.fields.keys};

      for (var key in keys) {
        var left = a.fields[key];
        var right = b.fields[key];
        if (left == null && right != null) {
          fields[key] = FieldShape(right.shape, right.presentCount, total);
        } else if (right == null && left != null) {
          fields[key] = FieldShape(left.shape, left.presentCount, total);
        } else if (left != null && right != null) {
          fields[key] = FieldShape(
            merge(left.shape, right.shape),
            left.presentCount + right.presentCount,
            total,
          );
        }
      }
      return ObjectShape(fields, total);
    }

    if (a is ArrayShape && b is ArrayShape) {
      JsonShape? element;
      if (a.element != null && b.element != null) {
        element = merge(a.element!, b.element!);
      } else {
        element = a.element ?? b.element;
      }
      return ArrayShape(
        element,
        math.min(a.minLength, b.minLength),
        math.max(a.maxLength, b.maxLength),
        a.samples + b.samples,
      );
    }

    // 类型都不一样：退化成“可能是这几种之一”，不假装成某一种
    return ScalarShape({kindOfShape(a), kindOfShape(b)}, a.samples + b.samples);
  }

  static JsonKind kindOfShape(JsonShape shape) {
    if (shape is ObjectShape) {
      return JsonKind.object;
    }
    if (shape is ArrayShape) {
      return JsonKind.array;
    }
    if (shape is ScalarShape) {
      return shape.kinds.first;
    }
    return JsonKind.string;
  }

  /// 导出成可 JSON 序列化的树，供导出文件和 UI 共用
  static Map<String, Object?> describe(JsonShape shape) {
    if (shape is ObjectShape) {
      var fields = <String, Object?>{};
      var keys = shape.fields.keys.toList()..sort();
      for (var key in keys) {
        var field = shape.fields[key]!;
        fields[key] = <String, Object?>{
          'shape': describe(field.shape),
          'required': !field.optional,
          'present': field.presentCount,
          'samples': field.samples,
        };
      }
      return <String, Object?>{'type': 'object', 'fields': fields};
    }

    if (shape is ArrayShape) {
      return <String, Object?>{
        'type': 'array',
        'items': shape.element == null ? null : describe(shape.element!),
        'length': <String, Object?>{'min': shape.minLength, 'max': shape.maxLength},
      };
    }

    if (shape is ScalarShape) {
      var kinds = shape.kinds.map((kind) => kindName(kind)).toList()..sort();
      return <String, Object?>{
        'type': kinds.length == 1 ? kinds.first : 'mixed',
        'types': kinds,
      };
    }

    return <String, Object?>{'type': 'unknown'};
  }

  static String kindName(JsonKind kind) => kind == JsonKind.nullValue ? 'null' : kind.name;
}
