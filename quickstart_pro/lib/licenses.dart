import 'dart:io';

/// Development licenses for the Quickstart apps, valid through December 31, 2027.
///
/// A license covers one SDK edition and the app's application ID (Android) or bundle
/// identifier (iOS). The iOS licenses also cover the bundle identifier with a suffix, such as
/// ai.qazsmartvision.quickstart.acme. Replace them with your own license in your app.
class Licenses {
  static const _android = {
    // Face SDK
    'ai.qazsmartvision.quickstart':
        'QSVL1.bGljZW5zZWU9cWF6IGZhY2UgZGVtbwpwcm9kdWN0PWZhY2UKcGxhdGZvcm09YW5kcm9pZAphcHA9YWkucWF6c21hcnR2aXNpb24uZmFjZWRlbW8KYXBwPWFpLnFhenNtYXJ0dmlzaW9uLnF1aWNrc3RhcnQKZXhwaXJlcz0yMDI3LTEyLTMxCg==.OZ6LmrVyx4z9+OiZjgjdbcfIcHsaroZ1k/wwqdbl9vBgCQhqcV6f+xN4yWuGJGXGzOqcPHPSREQur0pFiRQrCA==',
    // Face SDK Pro
    'ai.qazsmartvision.quickstart.pro':
        'QSVL1.bGljZW5zZWU9UWF6U21hcnRWaXNpb24gRmFjZSBTREsgUHJvIFF1aWNrc3RhcnQgKGRldmVsb3BtZW50KQpwcm9kdWN0PWZhY2UtcHJvCnBsYXRmb3JtPWFuZHJvaWQKYXBwPWFpLnFhenNtYXJ0dmlzaW9uLnF1aWNrc3RhcnQucHJvCmV4cGlyZXM9MjAyNy0xMi0zMQo=.jz5lJ0OA4HKuoCnRlnzhboSSJeIU3jQ/UOM4+OAr8IN8LYejlyAaT8XFMOSEBhopSg0NDqdzRA3ADRHcMxTMAQ==',
  };

  static const _ios = {
    // Face SDK
    'ai.qazsmartvision.quickstart':
        'QSVL1.bGljZW5zZWU9aW9zIGFwcApwcm9kdWN0PWZhY2UKcGxhdGZvcm09aW9zCmFwcD1haS5xYXpzbWFydHZpc2lvbi5xdWlja3N0YXJ0CmFwcD1haS5xYXpzbWFydHZpc2lvbi5xdWlja3N0YXJ0LioKZXhwaXJlcz0yMDI3LTEyLTMxCg==.dSNWLDeEQwMJi4ZSmfIaJ0Vzayqe++TK6k7HdaxNMxyCt8bPg6srqYJgWSfOC4LClaGBIU1yFjiqY5ec7bj7Cg==',
    // Face SDK Pro
    'ai.qazsmartvision.quickstart.pro':
        'QSVL1.bGljZW5zZWU9aW9zIGFwcApwcm9kdWN0PWZhY2UtcHJvCnBsYXRmb3JtPWlvcwphcHA9YWkucWF6c21hcnR2aXNpb24ucXVpY2tzdGFydC5wcm8KYXBwPWFpLnFhenNtYXJ0dmlzaW9uLnF1aWNrc3RhcnQucHJvLioKZXhwaXJlcz0yMDI3LTEyLTMxCg==.QB1oQ0wOuAIO60CRx6hYqdYstJ3KxxuS1HrJjPrHfBgwRdB7FEaxQ2M9f6Yl8EzmMUnzG3OeueEixumXLfp3AA==',
  };

  /// The license for [appId]: its own entry, or else the longest entry it extends with a
  /// suffix (for example "ai.qazsmartvision.quickstart.pro.acme" uses "ai.qazsmartvision.quickstart.pro").
  static String forApp(String appId) {
    final licenses = Platform.isIOS ? _ios : _android;
    if (licenses[appId] case final license?) return license;
    String? best;
    for (final key in licenses.keys) {
      if (appId.startsWith('$key.') && (best == null || key.length > best.length)) best = key;
    }
    return best == null ? '' : licenses[best]!;
  }
}
