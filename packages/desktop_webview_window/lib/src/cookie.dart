class WebviewCookie {
  final String name;
  final String value;
  final String domain;
  final String path;
  final DateTime? expires;
  final bool secure;
  final bool httpOnly;
  final bool sessionOnly;

  /// Comic Translate Screen (Windows): 0 none, 1 lax, 2 strict; -1 unknown.
  final int sameSite;

  WebviewCookie({
    required this.name,
    required this.value,
    required this.domain,
    required this.path,
    required this.expires,
    required this.secure,
    required this.httpOnly,
    required this.sessionOnly,
    this.sameSite = -1,
  });

  factory WebviewCookie.fromJson(Map<String, dynamic> json) {
    return WebviewCookie(
      name: json['name'],
      value: json['value'],
      domain: json['domain'],
      expires: json['expires'] == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(
              ((json['expires'] as num) * 1000).toInt(),
            ),
      httpOnly: json['httpOnly'] ?? false,
      path: json['path'],
      secure: json['secure'] ?? false,
      sessionOnly: json['sessionOnly'] ?? false,
      sameSite: (json['sameSite'] as num?)?.toInt() ?? -1,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'value': value,
      'domain': domain,
      'path': path,
      'expires':
          expires == null ? null : expires!.millisecondsSinceEpoch ~/ 1000,
      'secure': secure,
      'httpOnly': httpOnly,
      'sessionOnly': sessionOnly,
      'sameSite': sameSite,
    };
  }
}
