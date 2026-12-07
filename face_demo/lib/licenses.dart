import 'dart:io';

/// Development licenses for the Face Demo apps, valid through December 31, 2027.
///
/// A license covers one SDK edition and the app's application ID (Android) or bundle
/// identifier (iOS). The iOS licenses also cover the bundle identifier with a suffix, such as
/// ai.qazsmartvision.facedemo.acme. Replace them with your own license in your app.
class Licenses {
  static const _android = {
    // Face SDK
    'ai.qazsmartvision.facedemo':
        'QSVL1.bGljZW5zZWU9UWF6U21hcnRWaXNpb24gRmFjZSBEZW1vIChkZXZlbG9wbWVudCkKcHJvZHVjdD1mYWNlCnBsYXRmb3JtPWFuZHJvaWQKYXBwPWFpLnFhenNtYXJ0dmlzaW9uLmZhY2VkZW1vCmV4cGlyZXM9MjAyNy0xMi0zMQo=.iP3QxYSHTpqcQUllwTOfevH/gE2qjyLY3Mn65bN5e+/UShQic1cST2gDl5q6ubE+LEUaLGg30txtvmuCMN3yCg==',
    // Face SDK Pro
    'ai.qazsmartvision.facedemo.pro':
        'QSVL1.bGljZW5zZWU9UWF6U21hcnRWaXNpb24gRmFjZSBEZW1vIFBybyAoZGV2ZWxvcG1lbnQpCnByb2R1Y3Q9ZmFjZS1wcm8KcGxhdGZvcm09YW5kcm9pZAphcHA9YWkucWF6c21hcnR2aXNpb24uZmFjZWRlbW8ucHJvCmV4cGlyZXM9MjAyNy0xMi0zMQo=.TtuSJI10gnXgMf6Mkvydjx8ENyy4jVpNhQ4diffXkTNnozGlEyxdRjwyHO/otl+kRzZVhIJBKizxvJExkng7Cg==',
  };

  static const _ios = {
    // Face SDK
    'ai.qazsmartvision.facedemo':
        'QSVL1.bGljZW5zZWU9aW9zIGFwcApwcm9kdWN0PWZhY2UKcGxhdGZvcm09aW9zCmFwcD1haS5xYXpzbWFydHZpc2lvbi5mYWNlZGVtbwphcHA9YWkucWF6c21hcnR2aXNpb24uZmFjZWRlbW8uKgpleHBpcmVzPTIwMjctMTItMzEK.nyK9Whql8Il2O9H7l//arSPu7aUu+WCZi2yfadjUwD6B1x4lIzS9askVH1qGLuxe0/0QLzouUbgpAsvF0dIJCQ==',
    // Face SDK Pro
    'ai.qazsmartvision.facedemo.pro':
        'QSVL1.bGljZW5zZWU9aW9zIGFwcApwcm9kdWN0PWZhY2UtcHJvCnBsYXRmb3JtPWlvcwphcHA9YWkucWF6c21hcnR2aXNpb24uZmFjZWRlbW8ucHJvCmFwcD1haS5xYXpzbWFydHZpc2lvbi5mYWNlZGVtby5wcm8uKgpleHBpcmVzPTIwMjctMTItMzEK.rqaT/RzgOWfze1C9A/X557vk+v5FJazbLPAvIONBRtbHMayHwPM+4OVG0KtEBGi23qavO/SbPmtCrOPPYn9dDw==',
  };

  /// The license for [appId]: its own entry, or else the longest entry it extends with a
  /// suffix (for example "ai.qazsmartvision.facedemo.pro.acme" uses "ai.qazsmartvision.facedemo.pro").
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
