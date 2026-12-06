import 'package:url_launcher/url_launcher.dart';

/// Opens the phone app for user confirmation; never places a call directly.
Future<bool> openPlaceDialer(String phone,
    {Future<bool> Function(Uri)? open}) async {
  final text = phone.trim();
  if (!RegExp(r'^\+?[\d\s().-]+$').hasMatch(text)) return false;
  var cleaned = text.replaceAll(RegExp(r'[^\d+]'), '');
  // Some dataset hotlines include +84 even though 1800/1900 are local codes.
  if (RegExp(r'^\+84(?:1800|1900)\d{4,6}$').hasMatch(cleaned)) {
    cleaned = cleaned.substring(3);
  }
  final digits = cleaned.replaceAll('+', '');
  if (digits.length < 4 || digits.length > 15) return false;
  final uri = Uri(scheme: 'tel', path: cleaned);
  // Package-visibility checks can report false even when a dialer exists.
  // Attempt the actual launch and let the caller handle false or an exception.
  if (open != null) return open(uri);
  return launchUrl(uri, mode: LaunchMode.externalApplication);
}
