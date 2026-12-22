import 'package:pointycastle/asymmetric/api.dart';
import 'package:proxypin/network/util/cert/basic_constraints.dart';
import 'package:proxypin/network/util/cert/extension.dart';
import 'package:proxypin/network/util/cert/key_usage.dart';
import 'package:proxypin/network/util/cert/x509.dart';
import 'package:proxypin/network/util/crypto.dart';

/// 测试用自签 CA。
///
/// 仓库不再内置共享 CA(私钥不能随安装包分发), 需要 CA 的测试自己生成一张,
/// 私钥只存在于测试进程内, 不落盘。
class TestCa {
  final String pem;
  final RSAPrivateKey privateKey;
  final RSAPublicKey publicKey;

  TestCa._(this.pem, this.privateKey, this.publicKey);

  static TestCa generate({String commonName = 'ProxyPin Test CA'}) {
    var keyPair = CryptoUtils.generateRSAKeyPair();
    var publicKey = keyPair.publicKey as RSAPublicKey;
    var privateKey = keyPair.privateKey as RSAPrivateKey;
    var subject = <String, String>{
      'C': 'CN',
      'ST': 'BJ',
      'L': 'Beijing',
      'O': 'Proxy',
      'OU': 'ProxyPin',
      'CN': commonName,
    };

    var pem = X509Utils.generateSelfSignedCertificate(
      null,
      publicKey,
      privateKey,
      825,
      sans: [commonName],
      serialNumber: '1',
      signatureAlgorithm: X509Utils.signatureAlgorithmFor(privateKey),
      issuer: subject,
      subject: subject,
      keyUsage: ExtensionKeyUsage(ExtensionKeyUsage.keyCertSign),
      extKeyUsage: [ExtendedKeyUsage.SERVER_AUTH],
      basicConstraints: BasicConstraints(isCA: true),
    );

    return TestCa._(pem, privateKey, publicKey);
  }
}
