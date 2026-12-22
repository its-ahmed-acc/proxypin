import '../network/http/http.dart';

/// 抓包记录的精简快照。
///
/// 分析逻辑只依赖这个结构：测试不需要构造完整的运行时对象，
/// 导出结果里也不会混进 UI 或代理内部状态。
class RequestSample {
  final String method;
  final String url;
  final int? statusCode;
  final String? requestBody;
  final String? responseBody;
  final int? durationMs;

  const RequestSample({
    required this.method,
    required this.url,
    this.statusCode,
    this.requestBody,
    this.responseBody,
    this.durationMs,
  });

  factory RequestSample.fromHttpRequest(HttpRequest request) {
    var response = request.response;
    int? duration;
    if (response != null) {
      duration = response.responseTime.difference(request.requestTime).inMilliseconds;
    }

    return RequestSample(
      method: request.method.name.toUpperCase(),
      url: request.requestUrl,
      statusCode: response?.status.code,
      requestBody: request.bodyAsString,
      responseBody: response?.bodyAsString,
      durationMs: duration,
    );
  }
}
