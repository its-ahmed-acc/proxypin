import 'request_sample.dart';

/// 一个接口的标识：方法 + 主机 + 去掉具体 id 的路径模板。
class EndpointId {
  final String method;
  final String host;
  final String pathTemplate;

  const EndpointId(this.method, this.host, this.pathTemplate);

  String get label => '$method $pathTemplate';

  @override
  bool operator ==(Object other) =>
      other is EndpointId && other.method == method && other.host == host && other.pathTemplate == pathTemplate;

  @override
  int get hashCode => Object.hash(method, host, pathTemplate);

  @override
  String toString() => '$method $host$pathTemplate';
}

class EndpointGroup {
  final EndpointId id;
  final List<RequestSample> samples;

  EndpointGroup(this.id, this.samples);

  int get count => samples.length;

  Set<int> get statusCodes => samples.map((e) => e.statusCode).whereType<int>().toSet();

  int? get averageDurationMs {
    var durations = samples.map((e) => e.durationMs).whereType<int>().toList();
    if (durations.isEmpty) {
      return null;
    }
    var total = durations.fold<int>(0, (sum, value) => sum + value);
    return (total / durations.length).round();
  }
}

/// 把零散的抓包记录归并成接口。
///
/// 路径里会变的部分（数字 id、UUID、长 hash、不透明 token）换成占位符，
/// 否则 /users/1 和 /users/2 会被当成两个接口。
class EndpointGrouper {
  static final RegExp _digits = RegExp(r'^\d+$');
  static final RegExp _uuid = RegExp(r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$');
  static final RegExp _hex = RegExp(r'^[0-9a-fA-F]{16,}$');
  static final RegExp _opaque = RegExp(r'^[A-Za-z0-9_\-.]{20,}$');

  static String hostOf(String url) {
    var uri = Uri.tryParse(url);
    if (uri == null || uri.host.isEmpty) {
      return '';
    }
    return uri.hasPort ? '${uri.host}:${uri.port}' : uri.host;
  }

  static String pathTemplateOf(String url) {
    var uri = Uri.tryParse(url);
    var path = (uri == null || uri.path.isEmpty) ? '/' : uri.path;
    var segments = path.split('/').map((segment) {
      if (segment.isEmpty) {
        return segment;
      }
      if (_digits.hasMatch(segment) || _uuid.hasMatch(segment)) {
        return r'{id}';
      }
      if (_hex.hasMatch(segment)) {
        return r'{hash}';
      }
      if (_opaque.hasMatch(segment)) {
        return r'{token}';
      }
      return segment;
    }).toList();

    var template = segments.join('/');
    return template.isEmpty ? '/' : template;
  }

  static EndpointId endpointOf(RequestSample sample) =>
      EndpointId(sample.method, hostOf(sample.url), pathTemplateOf(sample.url));

  /// 按接口聚合，请求多的排在前面。
  static List<EndpointGroup> group(Iterable<RequestSample> samples) {
    var buckets = <EndpointId, List<RequestSample>>{};
    for (var sample in samples) {
      buckets.putIfAbsent(endpointOf(sample), () => <RequestSample>[]).add(sample);
    }

    var groups = buckets.entries.map((entry) => EndpointGroup(entry.key, entry.value)).toList();
    groups.sort((a, b) {
      var byCount = b.count.compareTo(a.count);
      if (byCount != 0) {
        return byCount;
      }
      return a.id.toString().compareTo(b.id.toString());
    });
    return groups;
  }
}
