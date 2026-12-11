import 'package:url_launcher/url_launcher.dart';

typedef AbridorLink = Future<bool> Function(Uri uri);

Future<bool> abrirLinkExterno(Uri uri) async {
  try {
    return await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
      webOnlyWindowName: '_blank',
    );
  } catch (_) {
    return false;
  }
}
