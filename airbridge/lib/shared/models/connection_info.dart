class ConnectionInfo {
  final String ip;
  final int port;
  final String token;
  final String deviceName;
  final String version;

  ConnectionInfo({
    required this.ip,
    required this.port,
    required this.token,
    required this.deviceName,
    this.version = '1.0.0',
  });

  factory ConnectionInfo.fromJson(Map<String, dynamic> json) {
    return ConnectionInfo(
      ip: json['ip'] ?? '',
      port: json['port'] ?? 0,
      token: json['token'] ?? '',
      deviceName: json['device'] ?? 'Unknown Device',
      version: json['v'] ?? '1.0.0',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'ip': ip,
      'port': port,
      'token': token,
      'device': deviceName,
      'v': version,
    };
  }

  String get displayAddress => '$ip:$port';

  bool get isValid {
    return ip.isNotEmpty && 
           port > 0 && 
           port < 65536 && 
           token.isNotEmpty;
  }

  Uri get httpUri => Uri(scheme: 'http', host: ip, port: port);

  ConnectionInfo copyWith({
    String? ip,
    int? port,
    String? token,
    String? deviceName,
    String? version,
  }) {
    return ConnectionInfo(
      ip: ip ?? this.ip,
      port: port ?? this.port,
      token: token ?? this.token,
      deviceName: deviceName ?? this.deviceName,
      version: version ?? this.version,
    );
  }

  @override
  String toString() => 'ConnectionInfo($displayAddress, device: $deviceName)';
}
