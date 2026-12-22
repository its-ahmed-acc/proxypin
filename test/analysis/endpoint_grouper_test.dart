import 'package:flutter_test/flutter_test.dart';
import 'package:proxypin/analysis/endpoint_grouper.dart';
import 'package:proxypin/analysis/request_sample.dart';

RequestSample sample(String method, String url, {int? status, int? duration}) =>
    RequestSample(method: method, url: url, statusCode: status, durationMs: duration);

void main() {
  group('pathTemplateOf', () {
    test('数字 id 换成占位符', () {
      expect(EndpointGrouper.pathTemplateOf('https://api.test/users/42/orders/7'), '/users/{id}/orders/{id}');
    });

    test('UUID 换成占位符', () {
      expect(
        EndpointGrouper.pathTemplateOf('https://api.test/users/3f2504e0-4f89-11d3-9a0c-0305e82c3301'),
        '/users/{id}',
      );
    });

    test('长 hash 换成 {hash}, 不透明 token 换成 {token}', () {
      expect(EndpointGrouper.pathTemplateOf('https://api.test/files/9f8e7d6c5b4a3210'), '/files/{hash}');
      expect(EndpointGrouper.pathTemplateOf('https://api.test/s/AbCdEfGhIjKlMnOpQrStUvWx'), '/s/{token}');
    });

    test('查询串被丢掉, 路径原样保留', () {
      expect(EndpointGrouper.pathTemplateOf('https://api.test/v2/search?q=cairo&page=2'), '/v2/search');
    });

    test('根路径和端口', () {
      expect(EndpointGrouper.pathTemplateOf('https://api.test:8443/'), '/');
      expect(EndpointGrouper.hostOf('https://api.test:8443/x'), 'api.test:8443');
    });
  });

  group('group', () {
    test('同一接口的不同 id 合并成一组, 并按请求数排序', () {
      var groups = EndpointGrouper.group([
        sample('GET', 'https://api.test/users/1', status: 200, duration: 100),
        sample('GET', 'https://api.test/users/2', status: 200, duration: 300),
        sample('GET', 'https://api.test/users/3', status: 404, duration: 200),
        sample('POST', 'https://api.test/users/1', status: 201, duration: 50),
      ]);

      expect(groups.length, 2);
      expect(groups.first.id.label, 'GET /users/{id}');
      expect(groups.first.count, 3);
      expect(groups.first.statusCodes, {200, 404});
      expect(groups.first.averageDurationMs, 200);
      expect(groups.last.id.label, 'POST /users/{id}');
    });

    test('不同主机分开算', () {
      var groups = EndpointGrouper.group([
        sample('GET', 'https://a.test/health'),
        sample('GET', 'https://b.test/health'),
      ]);

      expect(groups.length, 2);
    });

    test('没有耗时数据时平均值为 null 而不是 0', () {
      var groups = EndpointGrouper.group([sample('GET', 'https://api.test/ping')]);
      expect(groups.single.averageDurationMs, isNull);
      expect(groups.single.statusCodes, isEmpty);
    });
  });
}
