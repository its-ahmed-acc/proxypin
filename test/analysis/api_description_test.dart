import 'package:flutter_test/flutter_test.dart';
import 'package:proxypin/analysis/api_description.dart';
import 'package:proxypin/analysis/request_sample.dart';
import 'package:proxypin/analysis/traffic_analysis.dart';

List<RequestSample> samples() => [
      RequestSample(
        method: 'GET',
        url: 'https://api.test/users/1',
        statusCode: 200,
        durationMs: 120,
        responseBody: '{"id":1,"name":"ahmed","email":"a@b.c"}',
      ),
      RequestSample(
        method: 'GET',
        url: 'https://api.test/users/2',
        statusCode: 200,
        durationMs: 80,
        responseBody: '{"id":2,"name":"sara"}',
      ),
      RequestSample(
        method: 'POST',
        url: 'https://api.test/users/1',
        statusCode: 201,
        requestBody: '{"name":"omar"}',
        responseBody: '<html>ok</html>',
      ),
    ];

void main() {
  test('按接口聚合, JSON 响应合并成一份结构, 非 JSON 单独计数', () {
    var analyzed = TrafficAnalysis.analyze(samples());
    var getUsers = analyzed.firstWhere((endpoint) => endpoint.method == 'GET');
    var postUsers = analyzed.firstWhere((endpoint) => endpoint.method == 'POST');

    expect(getUsers.group.count, 2);
    expect(getUsers.jsonResponses, 2);
    expect(getUsers.responseShape, isNotNull);
    expect(postUsers.nonJsonResponses, 1);
    expect(postUsers.requestShape, isNotNull);
  });

  test('导出的说明里每个接口一节, 可选字段有标记', () {
    var markdown = ApiDescription.toMarkdown(TrafficAnalysis.analyze(samples()));

    expect(markdown, contains('## GET /users/{id}'));
    expect(markdown, contains('- requests: 2'));
    expect(markdown, contains('- status codes: 200'));
    expect(markdown, contains('- email: string (optional)'));
    expect(markdown, contains('- id: number'));
    expect(markdown, contains('## POST /users/{id}'));
    expect(markdown, contains('non-JSON responses: 1'));
  });

  test('不是 JSON 的内容不会被当成 JSON 解析', () {
    expect(TrafficAnalysis.decodeJson('<html></html>'), isNull);
    expect(TrafficAnalysis.decodeJson('  '), isNull);
    expect(TrafficAnalysis.decodeJson('{broken'), isNull);
    expect(TrafficAnalysis.decodeJson('{"a":1}'), isA<Map>());
  });
}
