import 'json_shape.dart';
import 'traffic_analysis.dart';

/// 把分析结果写成一份人能读的接口说明（Markdown）。
class ApiDescription {
  static String toMarkdown(List<AnalyzedEndpoint> endpoints) {
    var buffer = StringBuffer();
    buffer.writeln('# API description');
    buffer.writeln();
    buffer.writeln('${endpoints.length} endpoint(s) observed.');
    buffer.writeln();

    for (var endpoint in endpoints) {
      buffer.writeln('## ${endpoint.method} ${endpoint.pathTemplate}');
      buffer.writeln();
      buffer.writeln('- host: ${endpoint.host}');
      buffer.writeln('- requests: ${endpoint.group.count}');

      var codes = endpoint.group.statusCodes.toList()..sort();
      buffer.writeln('- status codes: ${codes.isEmpty ? "unknown" : codes.join(", ")}');

      var average = endpoint.group.averageDurationMs;
      if (average != null) {
        buffer.writeln('- average duration: ${average}ms');
      }

      if (endpoint.nonJsonResponses > 0) {
        buffer.writeln('- non-JSON responses: ${endpoint.nonJsonResponses}');
      }

      if (endpoint.requestShape != null) {
        buffer.writeln();
        buffer.writeln('Request body:');
        buffer.writeln();
        writeShape(buffer, endpoint.requestShape!, 0);
      }

      if (endpoint.responseShape != null) {
        buffer.writeln();
        buffer.writeln('Response body:');
        buffer.writeln();
        writeShape(buffer, endpoint.responseShape!, 0);
      }

      buffer.writeln();
    }

    return buffer.toString();
  }

  static void writeShape(StringBuffer buffer, JsonShape shape, int depth) {
    var indent = '  ' * depth;

    if (shape is ObjectShape) {
      var keys = shape.fields.keys.toList()..sort();
      for (var key in keys) {
        var field = shape.fields[key]!;
        var optional = field.optional ? ' (optional)' : '';
        var inner = field.shape;
        if (inner is ObjectShape || inner is ArrayShape) {
          buffer.writeln('$indent- $key:$optional');
          writeShape(buffer, inner, depth + 1);
        } else {
          buffer.writeln('$indent- $key: ${scalarName(inner)}$optional');
        }
      }
      return;
    }

    if (shape is ArrayShape) {
      buffer.writeln('${indent}array of:');
      if (shape.element == null) {
        buffer.writeln('$indent  (empty)');
      } else {
        writeShape(buffer, shape.element!, depth + 1);
      }
      return;
    }

    buffer.writeln('$indent${scalarName(shape)}');
  }

  static String scalarName(JsonShape shape) {
    if (shape is ScalarShape) {
      var kinds = shape.kinds.map(JsonShapeInferrer.kindName).toList()..sort();
      return kinds.join(' | ');
    }
    return 'unknown';
  }
}
