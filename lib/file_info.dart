// AIGC START
/// 文件信息类，包含文件的基本信息
class FileInfo {
  /// 文件路径
  final String path;
  
  /// 文件名
  final String name;
  
  /// 文件URI
  final String uri;
  
  /// 文件大小（字节）
  final int size;
  
  /// 文件类型
  final String type;
  
  /// 设备IMEI
  final String imei;
  
  /// 文件最后修改时间
  final DateTime lastModified;
  
  /// 文件创建时间
  final DateTime createdAt;

  const FileInfo({
    required this.path,
    required this.name,
    required this.uri,
    required this.size,
    required this.type,
    required this.imei,
    required this.lastModified,
    required this.createdAt,
  });

  /// 从Map创建FileInfo实例
  factory FileInfo.fromMap(Map<String, dynamic> map) {
    return FileInfo(
      path: map['path'] ?? '',
      name: map['name'] ?? '',
      uri: map['uri'] ?? '',
      size: map['size'] ?? 0,
      type: map['type'] ?? '',
      imei: map['imei'] ?? '',
      lastModified: DateTime.tryParse(map['lastModified'] ?? '') ?? DateTime.now(),
      createdAt: DateTime.tryParse(map['createdAt'] ?? '') ?? DateTime.now(),
    );
  }

  /// 转换为Map
  Map<String, dynamic> toMap() {
    return {
      'path': path,
      'name': name,
      'uri': uri,
      'size': size,
      'type': type,
      'imei': imei,
      'lastModified': lastModified.toIso8601String(),
      'createdAt': createdAt.toIso8601String(),
    };
  }

  /// 复制并修改部分属性
  FileInfo copyWith({
    String? path,
    String? name,
    String? uri,
    int? size,
    String? type,
    String? imei,
    DateTime? lastModified,
    DateTime? createdAt,
  }) {
    return FileInfo(
      path: path ?? this.path,
      name: name ?? this.name,
      uri: uri ?? this.uri,
      size: size ?? this.size,
      type: type ?? this.type,
      imei: imei ?? this.imei,
      lastModified: lastModified ?? this.lastModified,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  String toString() {
    return 'FileInfo(path: $path, name: $name, uri: $uri, size: $size, type: $type, imei: $imei)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is FileInfo &&
        other.path == path &&
        other.name == name &&
        other.uri == uri &&
        other.size == size &&
        other.type == type &&
        other.imei == imei;
  }

  @override
  int get hashCode {
    return path.hashCode ^
        name.hashCode ^
        uri.hashCode ^
        size.hashCode ^
        type.hashCode ^
        imei.hashCode;
  }
}
// AIGC END
