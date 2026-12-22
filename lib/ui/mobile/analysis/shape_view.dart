import 'package:flutter/material.dart';
import 'package:proxypin/analysis/json_shape.dart';

/// 把推断出来的 JSON 结构画成一棵树。
///
/// 可选字段单独标出来，因为“有时有、有时没有”正是接口文档最容易漏掉的信息。
class ShapeView extends StatelessWidget {
  final JsonShape shape;

  const ShapeView({super.key, required this.shape});

  @override
  Widget build(BuildContext context) {
    var rows = <Widget>[];
    _collect(context, shape, 0, rows);

    if (rows.isEmpty) {
      return const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Text('no fields'));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: rows);
  }

  void _collect(BuildContext context, JsonShape node, int depth, List<Widget> rows) {
    var labelStyle = Theme.of(context).textTheme.bodyMedium;
    var hintStyle = Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.grey[600]);
    var indent = EdgeInsets.only(left: depth * 16.0, top: 2, bottom: 2);

    if (node is ObjectShape) {
      var keys = node.fields.keys.toList()..sort();
      for (var key in keys) {
        var field = node.fields[key]!;
        rows.add(Padding(
          padding: indent,
          child: Row(children: [
            Expanded(child: Text(key, style: labelStyle)),
            Text(scalarLabel(field.shape), style: hintStyle),
            if (field.optional)
              Padding(
                padding: const EdgeInsets.only(left: 6),
                child: Text('optional', style: hintStyle?.copyWith(color: Colors.orange)),
              ),
          ]),
        ));
        var inner = field.shape;
        if (inner is ObjectShape || inner is ArrayShape) {
          _collect(context, inner, depth + 1, rows);
        }
      }
      return;
    }

    if (node is ArrayShape) {
      rows.add(Padding(
        padding: indent,
        child: Text('[${node.minLength}..${node.maxLength}] items', style: hintStyle),
      ));
      if (node.element != null) {
        _collect(context, node.element!, depth + 1, rows);
      }
      return;
    }

    rows.add(Padding(padding: indent, child: Text(scalarLabel(node), style: labelStyle)));
  }

  static String scalarLabel(JsonShape shape) {
    if (shape is ObjectShape) {
      return 'object';
    }
    if (shape is ArrayShape) {
      return 'array';
    }
    if (shape is ScalarShape) {
      var kinds = shape.kinds.map(JsonShapeInferrer.kindName).toList()..sort();
      return kinds.join(' | ');
    }
    return 'unknown';
  }
}
