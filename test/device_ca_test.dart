import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:proxypin/network/util/cert/extension.dart';
import 'package:proxypin/network/util/cert/key_usage.dart';
import 'package:proxypin/network/util/cert/x509.dart';
import 'package:proxypin/network/util/crts.dart';

/// 把应用数据目录指向一个临时目录, 让 CA 文件落在测试能读的地方
class _FakePathProvider extends PathProviderPlatform with MockPlatformInterfaceMixin {
  _FakePathProvider(this.root);

  final String root;

  @override
  Future<String?> getApplicationSupportPath() async => root;

  @override
  Future<String?> getTemporaryPath() async => root;
}

void main() {
  late Directory temp;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('proxypin_ca_test');
    PathProviderPlatform.instance = _FakePathProvider(temp.path);
  });

  tearDown(() async {
    if (await temp.exists()) {
      await temp.delete(recursive: true);
    }
  });

  File caFile() => File('${temp.path}${Platform.pathSeparator}ca.crt');
  File keyFile() => File('${temp.path}${Platform.pathSeparator}ca_key.pem');

  test('首次运行在本机生成 CA, 之后复用同一张', () async {
    expect(await caFile().exists(), isFalse);
    expect(await keyFile().exists(), isFalse);

    await CertificateManager.ensureDeviceRootCA();

    expect(await caFile().exists(), isTrue);
    expect(await keyFile().exists(), isTrue);

    var firstPem = await caFile().readAsString();
    var firstKey = await keyFile().readAsString();

    // 再调用一次不能重新生成, 否则已安装的 CA 会失效
    await CertificateManager.ensureDeviceRootCA();
    await CertificateManager.ensureDeviceRootCA();

    expect(await caFile().readAsString(), firstPem);
    expect(await keyFile().readAsString(), firstKey);
  });

  test('生成的证书是一张自签 CA: issuer==subject, CA:TRUE, keyCertSign', () async {
    await CertificateManager.ensureDeviceRootCA();
    var cert = X509Utils.x509CertificateFromPem(await caFile().readAsString());

    expect(cert.subject['2.5.4.3'], contains('ProxyPin CA'));
    expect(cert.issuer['2.5.4.3'], cert.subject['2.5.4.3']);
    expect(cert.extKeyUsage, contains(ExtendedKeyUsage.SERVER_AUTH));
    expect(cert.sha256Thumbprint, isNotNull);

    // CA 标志与 keyCertSign 必须在 basic constraints / key usage 里
    var extensions = cert.extensions;
    expect(extensions, isNotNull);
    expect(extensions!.cA, isTrue);
    expect(extensions.keyUsage, contains(KeyUsage.KEY_CERT_SIGN));
  });

  test('两台设备各自生成的 CA 不同, 私钥不会随安装包分发', () async {
    await CertificateManager.ensureDeviceRootCA();
    var deviceOne = X509Utils.x509CertificateFromPem(await caFile().readAsString());

    var other = await Directory.systemTemp.createTemp('proxypin_ca_other');
    try {
      PathProviderPlatform.instance = _FakePathProvider(other.path);
      await CertificateManager.ensureDeviceRootCA();
      var deviceTwo =
          X509Utils.x509CertificateFromPem(await File('${other.path}${Platform.pathSeparator}ca.crt').readAsString());

      expect(deviceTwo.sha256Thumbprint, isNot(deviceOne.sha256Thumbprint));
    } finally {
      await other.delete(recursive: true);
    }
  });

  test('certificateFile() 在没有 CA 时自动生成, 不会去读安装包里的资源', () async {
    var file = await CertificateManager.certificateFile();
    expect(await file.exists(), isTrue);
    expect(await file.readAsString(), contains('BEGIN CERTIFICATE'));

    var key = await CertificateManager.privateKeyFile();
    expect(await key.readAsString(), contains('PRIVATE KEY'));
  });

  test('重置会换成一张新的 CA', () async {
    await CertificateManager.ensureDeviceRootCA();
    var before = X509Utils.x509CertificateFromPem(await caFile().readAsString()).sha256Thumbprint;

    await CertificateManager.resetDefaultRootCA();

    var after = X509Utils.x509CertificateFromPem(await caFile().readAsString()).sha256Thumbprint;
    expect(after, isNot(before));
  });
}
