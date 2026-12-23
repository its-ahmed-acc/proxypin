import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:proxypin/analysis/api_description.dart';
import 'package:proxypin/analysis/request_sample.dart';
import 'package:proxypin/analysis/response_diff.dart';
import 'package:proxypin/analysis/traffic_analysis.dart';
import 'package:proxypin/network/http/http.dart';

import 'diff_view.dart';
import 'shape_view.dart';

/// 把抓到的请求按接口归并，看结构、比差异、导出说明。
class ApiAnalysisPage extends StatefulWidget {
  final Iterable<HttpRequest> requests;

  /// 导出动作，测试里可以换成记录回调；不传就复制到剪贴板
  final Future<void> Function(String markdown)? onExport;

  const ApiAnalysisPage({super.key, required this.requests, this.onExport});

  @override
  State<ApiAnalysisPage> createState() => _ApiAnalysisPageState();
}

class _ApiAnalysisPageState extends State<ApiAnalysisPage> {
  late List<AnalyzedEndpoint> endpoints;

  @override
  void initState() {
    super.initState();
    endpoints = TrafficAnalysis.analyze(widget.requests.map((request) => RequestSample.fromHttpRequest(request)));
  }

  Future<void> _export() async {
    var markdown = ApiDescription.toMarkdown(endpoints);
    if (widget.onExport != null) {
      await widget.onExport!(markdown);
      return;
    }
    await Clipboard.setData(ClipboardData(text: markdown));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('API description copied')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('API analysis'),
        actions: [
          IconButton(
            tooltip: 'Export description',
            onPressed: endpoints.isEmpty ? null : _export,
            icon: const Icon(Icons.ios_share),
          )
        ],
      ),
      body: endpoints.isEmpty
          ? const Center(child: Text('No requests captured yet'))
          : ListView.builder(
              itemCount: endpoints.length,
              itemBuilder: (context, index) => EndpointTile(endpoint: endpoints[index]),
            ),
    );
  }
}

class EndpointTile extends StatelessWidget {
  final AnalyzedEndpoint endpoint;

  /// 高亮当前行（列表本身点开就进详情，这个标记给需要选中态的场景用）
  final bool selected;

  const EndpointTile({super.key, required this.endpoint, this.selected = false});

  @override
  Widget build(BuildContext context) {
    var codes = endpoint.group.statusCodes.toList()..sort();
    var subtitle = StringBuffer('${endpoint.host} · ${endpoint.group.count} requests');
    if (codes.isNotEmpty) {
      subtitle.write(' · ${codes.join(', ')}');
    }
    if (endpoint.jsonResponses > 0) {
      subtitle.write(' · ${endpoint.jsonResponses} JSON');
    }

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: ListTile(
        selected: selected,
        title: Text(endpoint.label, style: const TextStyle(fontFamily: 'monospace', fontSize: 14)),
        subtitle: Text(subtitle.toString()),
        trailing: endpoint.group.averageDurationMs == null
            ? null
            : Text('${endpoint.group.averageDurationMs}ms', style: const TextStyle(fontSize: 12)),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (context) => EndpointAnalysisPage(endpoint: endpoint)),
        ),
      ),
    );
  }
}

class EndpointAnalysisPage extends StatefulWidget {
  final AnalyzedEndpoint endpoint;

  const EndpointAnalysisPage({super.key, required this.endpoint});

  @override
  State<EndpointAnalysisPage> createState() => _EndpointAnalysisPageState();
}

class _EndpointAnalysisPageState extends State<EndpointAnalysisPage> {
  final Set<int> selected = {};

  void _toggle(int index) {
    setState(() {
      if (selected.contains(index)) {
        selected.remove(index);
        return;
      }
      if (selected.length == 2) {
        selected.remove(selected.first);
      }
      selected.add(index);
    });
  }

  void _compare() {
    if (selected.length != 2) {
      return;
    }
    var indexes = selected.toList()..sort();
    var first = widget.endpoint.group.samples[indexes[0]];
    var second = widget.endpoint.group.samples[indexes[1]];
    var diff = JsonComparator.compare(
      TrafficAnalysis.decodeJson(first.responseBody),
      TrafficAnalysis.decodeJson(second.responseBody),
    );

    Navigator.of(context).push(
      MaterialPageRoute(builder: (context) => ComparePage(diff: diff, first: first, second: second)),
    );
  }

  @override
  Widget build(BuildContext context) {
    var endpoint = widget.endpoint;
    var samples = endpoint.group.samples;

    return Scaffold(
      appBar: AppBar(title: Text(endpoint.label, style: const TextStyle(fontFamily: 'monospace', fontSize: 15))),
      floatingActionButton: selected.length == 2
          ? FloatingActionButton.extended(
              onPressed: _compare,
              icon: const Icon(Icons.compare_arrows),
              label: const Text('Compare'),
            )
          : null,
      body: ListView(
        padding: const EdgeInsets.only(bottom: 88),
        children: [
          _section('Overview', [
            _kv('host', endpoint.host),
            _kv('requests', '${endpoint.group.count}'),
            _kv('status codes', endpoint.group.statusCodes.isEmpty ? '-' : (endpoint.group.statusCodes.toList()..sort()).join(', ')),
            _kv('average', endpoint.group.averageDurationMs == null ? '-' : '${endpoint.group.averageDurationMs}ms'),
            _kv('JSON responses', '${endpoint.jsonResponses}'),
            if (endpoint.nonJsonResponses > 0) _kv('non-JSON responses', '${endpoint.nonJsonResponses}'),
          ]),
          if (endpoint.requestShape != null) _section('Request body', [ShapeView(shape: endpoint.requestShape!)]),
          if (endpoint.responseShape != null) _section('Response body', [ShapeView(shape: endpoint.responseShape!)]),
          _section('Captured requests', [
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Text('Pick two to compare their responses', style: TextStyle(fontSize: 12)),
            ),
            for (var index = 0; index < samples.length; index++)
              CheckboxListTile(
                dense: true,
                value: selected.contains(index),
                onChanged: (value) => _toggle(index),
                title: Text(_sampleLabel(samples[index]), style: const TextStyle(fontSize: 13)),
                subtitle: Text(_sampleSubtitle(samples[index]), style: const TextStyle(fontSize: 11)),
              ),
          ]),
        ],
      ),
    );
  }

  static String _sampleLabel(RequestSample sample) {
    var status = sample.statusCode == null ? 'pending' : '${sample.statusCode}';
    return '$status · ${sample.method}';
  }

  static String _sampleSubtitle(RequestSample sample) {
    var duration = sample.durationMs == null ? '' : ' · ${sample.durationMs}ms';
    var body = sample.responseBody ?? '';
    if (body.length > 80) {
      body = '${body.substring(0, 77)}...';
    }
    return '$body$duration';
  }

  Widget _kv(String key, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(children: [
        Text(key, style: TextStyle(color: Colors.grey[600], fontSize: 13)),
        const Spacer(),
        Text(value, style: const TextStyle(fontSize: 13)),
      ]),
    );
  }

  Widget _section(String title, List<Widget> children) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        ...children,
      ]),
    );
  }
}

class ComparePage extends StatelessWidget {
  final JsonDiff diff;
  final RequestSample first;
  final RequestSample second;

  const ComparePage({super.key, required this.diff, required this.first, required this.second});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('${diff.length} difference(s)')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            Expanded(child: Text('A: ${first.statusCode ?? "-"} · ${first.durationMs ?? "-"}ms', style: const TextStyle(fontSize: 12))),
            Expanded(child: Text('B: ${second.statusCode ?? "-"} · ${second.durationMs ?? "-"}ms', style: const TextStyle(fontSize: 12))),
          ]),
        ),
        const Divider(height: 1),
        Expanded(child: DiffView(diff: diff)),
      ]),
    );
  }
}
