import 'dart:convert';

import 'endpoint_grouper.dart';
import 'json_shape.dart';
import 'request_sample.dart';

/// 一个接口的完整分析结果：分组 + 请求/响应结构
class AnalyzedEndpoint {
  final EndpointGroup group;
  final JsonShape? requestShape;
  final JsonShape? responseShape;
  final int jsonResponses;
  final int nonJsonResponses;

  AnalyzedEndpoint(
    this.group, {
    this.requestShape,
    this.responseShape,
    this.jsonResponses = 0,
    this.nonJsonResponses = 0,
  });

  String get method => group.id.method;

  String get pathTemplate => group.id.pathTemplate;

  String get host => group.id.host;

  String get label => group.id.label;
}

class TrafficAnalysis {
  /// 把抓包记录按接口聚合，并对 JSON 请求/响应推断结构
  static List<AnalyzedEndpoint> analyze(Iterable<RequestSample> samples) {
    var groups = EndpointGrouper.group(samples);
    return groups.map(_analyzeGroup).toList();
  }

  static AnalyzedEndpoint _analyzeGroup(EndpointGroup group) {
    JsonShape? requestShape;
    JsonShape? responseShape;
    var jsonResponses = 0;
    var nonJsonResponses = 0;

    for (var sample in group.samples) {
      var requestJson = decodeJson(sample.requestBody);
      if (requestJson != null) {
        var shape = JsonShapeInferrer.infer(requestJson);
        requestShape = requestShape == null ? shape : JsonShapeInferrer.merge(requestShape, shape);
      }

      var responseJson = decodeJson(sample.responseBody);
      if (responseJson == null) {
        nonJsonResponses++;
      } else {
        jsonResponses++;
        var shape = JsonShapeInferrer.infer(responseJson);
        responseShape = responseShape == null ? shape : JsonShapeInferrer.merge(responseShape, shape);
      }
    }

    return AnalyzedEndpoint(
      group,
      requestShape: requestShape,
      responseShape: responseShape,
      jsonResponses: jsonResponses,
      nonJsonResponses: nonJsonResponses,
    );
  }

  /// 只在看起来是 JSON 时解析，避免把 HTML/二进制误当成 JSON
  static Object? decodeJson(String? body) {
    if (body == null) {
      return null;
    }
    var trimmed = body.trim();
    if (trimmed.isEmpty) {
      return null;
    }
    if (!(trimmed.startsWith('{') || trimmed.startsWith('['))) {
      return null;
    }
    try {
      return jsonDecode(trimmed);
    } catch (_) {
      return null;
    }
  }
}
