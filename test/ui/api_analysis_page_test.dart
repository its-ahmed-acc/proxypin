import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:proxypin/network/http/http.dart';
import 'package:proxypin/ui/mobile/analysis/analysis_page.dart';

HttpRequest captured(String url, {String method = 'GET', int status = 200, String? body, int durationMs = 100}) {
  var request = HttpRequest(method == 'POST' ? HttpMethod.post : HttpMethod.get, url);
  request.requestTime = DateTime(2026, 1, 1);
  var response = HttpResponse(HttpStatus(status, 'OK'));
  if (body != null) {
    response.body = utf8.encode(body);
  }
  response.responseTime = request.requestTime.add(Duration(milliseconds: durationMs));
  request.response = response;
  return request;
}

void main() {
  testWidgets('同一个接口的不同 id 只显示一行', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: ApiAnalysisPage(requests: [
        captured('https://api.test/users/1', body: '{"id":1}'),
        captured('https://api.test/users/2', body: '{"id":2}'),
        captured('https://api.test/health'),
      ]),
    ));
    await tester.pumpAndSettle();

    expect(find.text('GET /users/{id}'), findsOneWidget);
    expect(find.text('GET /health'), findsOneWidget);
    expect(find.textContaining('2 requests'), findsOneWidget);
  });

  testWidgets('打开接口能看到推断出来的字段, 可选字段有标记', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: ApiAnalysisPage(requests: [
        captured('https://api.test/users/1', body: '{"id":1,"email":"a@b.c"}'),
        captured('https://api.test/users/2', body: '{"id":2}'),
      ]),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text('GET /users/{id}'));
    await tester.pumpAndSettle();

    expect(find.text('Response body'), findsOneWidget);
    expect(find.text('id'), findsOneWidget);
    expect(find.text('email'), findsOneWidget);
    expect(find.text('optional'), findsOneWidget);
  });

  testWidgets('导出把说明交给回调', (tester) async {
    String? exported;
    await tester.pumpWidget(MaterialApp(
      home: ApiAnalysisPage(
        requests: [captured('https://api.test/users/1', body: '{"id":1}')],
        onExport: (markdown) async => exported = markdown,
      ),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Export description'));
    await tester.pumpAndSettle();

    expect(exported, isNotNull);
    expect(exported, contains('## GET /users/{id}'));
  });

  testWidgets('选两条请求能比出差异', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: ApiAnalysisPage(requests: [
        captured('https://api.test/users/1', body: '{"id":1,"name":"ahmed"}'),
        captured('https://api.test/users/1', body: '{"id":2,"name":"ahmed"}'),
      ]),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text('GET /users/{id}'));
    await tester.pumpAndSettle();

    var checkboxes = find.byType(CheckboxListTile);
    expect(checkboxes, findsNWidgets(2));
    await tester.tap(checkboxes.at(0));
    await tester.pumpAndSettle();
    await tester.tap(checkboxes.at(1));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Compare'));
    await tester.pumpAndSettle();

    expect(find.text('1 difference(s)'), findsOneWidget);
    expect(find.text(r'$.id'), findsOneWidget);
  });

  testWidgets('没有请求时给一句提示, 不崩', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: ApiAnalysisPage(requests: [])));
    await tester.pumpAndSettle();

    expect(find.text('No requests captured yet'), findsOneWidget);
  });
}
