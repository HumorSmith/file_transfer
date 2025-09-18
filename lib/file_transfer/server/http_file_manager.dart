// AIGC START
import 'dart:io';
import 'dart:convert';
import '../../file_info.dart';
/// HTTP文件管理器，负责管理所有文件和URI
class HttpFileManager {
  static final HttpFileManager _instance = HttpFileManager._internal();
  factory HttpFileManager() => _instance;
  HttpFileManager._internal();

  /// 文件信息映射表，key为文件路径
  final Map<String, FileInfo> _fileMap = {};
  
  /// 按IMEI分组的文件列表
  final Map<String, List<FileInfo>> _filesByImei = {};
  
  /// 文件名到路径的映射（支持多个同名文件）
  final Map<String, List<String>> _fileNameToPaths = {};

  /// 添加文件到管理器
  Future<bool> addFile(String filePath, String imei) async {
    try {
      final file = File(filePath);
      if (!await file.exists()) {
        return false;
      }

      final stat = await file.stat();
      final fileName = file.path.split('/').last;
      final fileExtension = fileName.split('.').last.toLowerCase();

      final fileInfo = FileInfo(
        path: filePath,
        name: fileName,
        uri: filePath, // 使用路径作为URI
        size: stat.size,
        type: _getMimeType(fileExtension),
        imei: imei,
        lastModified: stat.modified,
        createdAt: stat.changed,
      );

      _fileMap[filePath] = fileInfo;
      
      // 按IMEI分组
      _filesByImei.putIfAbsent(imei, () => []);
      _filesByImei[imei]!.add(fileInfo);
      
      // 按文件名分组
      _fileNameToPaths.putIfAbsent(fileName, () => []);
      _fileNameToPaths[fileName]!.add(filePath);

      return true;
    } catch (e) {
      print('添加文件失败: $e');
      return false;
    }
  }

  /// 通过路径获取文件信息
  FileInfo? getFileByPath(String path) {
    final fileInfo = _fileMap[path];
    
    // 打印请求的文件信息
    print('📁 客户端请求文件:');
    print('   路径: $path');
    if (fileInfo != null) {
      print('   ✅ 文件找到: ${fileInfo.name}');
      print('   📊 文件大小: ${_formatFileSize(fileInfo.size)}');
      print('   📄 文件类型: ${fileInfo.type}');
      print('   📱 设备IMEI: ${fileInfo.imei}');
      print('   📍 文件路径: ${fileInfo.path}');
      print('   🕒 最后修改: ${fileInfo.lastModified}');
    } else {
      print('   ❌ 文件未找到');
    }
    print('   ⏰ 请求时间: ${DateTime.now()}');
    print('   ──────────────────────────────────────');
    
    return fileInfo;
  }

  /// 通过文件名获取文件信息（返回第一个匹配的文件）
  FileInfo? getFileByName(String fileName) {
    final paths = _fileNameToPaths[fileName];
    if (paths == null || paths.isEmpty) return null;
    
    final firstPath = paths.first;
    final fileInfo = _fileMap[firstPath];
    
    // 打印文件名请求信息
    print('📄 客户端通过文件名请求文件:');
    print('   文件名: $fileName');
    if (fileInfo != null) {
      print('   ✅ 文件找到: ${fileInfo.name}');
      print('   📊 文件大小: ${_formatFileSize(fileInfo.size)}');
      print('   📄 文件类型: ${fileInfo.type}');
      print('   📱 设备IMEI: ${fileInfo.imei}');
      print('   📍 文件路径: ${fileInfo.path}');
      print('   🕒 最后修改: ${fileInfo.lastModified}');
      print('   📊 同名文件数量: ${paths.length}');
    } else {
      print('   ❌ 文件未找到');
    }
    print('   ⏰ 请求时间: ${DateTime.now()}');
    print('   ──────────────────────────────────────');
    
    return fileInfo;
  }

  /// 通过文件名获取所有匹配的文件
  List<FileInfo> getFilesByName(String fileName) {
    final paths = _fileNameToPaths[fileName] ?? [];
    final files = paths.map((path) => _fileMap[path]).where((file) => file != null).cast<FileInfo>().toList();
    
    // 打印文件名请求信息
    print('📄 客户端通过文件名请求所有匹配文件:');
    print('   文件名: $fileName');
    print('   📊 匹配文件数量: ${files.length}');
    if (files.isNotEmpty) {
      final totalSize = files.fold<int>(0, (sum, file) => sum + file.size);
      print('   📦 总大小: ${_formatFileSize(totalSize)}');
      print('   📋 文件列表:');
      for (int i = 0; i < files.length; i++) {
        final file = files[i];
        print('      ${i + 1}. ${file.name} (${_formatFileSize(file.size)}) - ${file.type} - IMEI: ${file.imei}');
        print('         路径: ${file.path}');
      }
    } else {
      print('   ❌ 没有找到匹配的文件');
    }
    print('   ⏰ 请求时间: ${DateTime.now()}');
    print('   ──────────────────────────────────────');
    
    return files;
  }

  /// 获取指定IMEI的所有文件
  List<FileInfo> getFilesByImei(String imei) {
    final files = _filesByImei[imei] ?? [];
    
    // 打印IMEI文件请求信息
    print('📱 客户端请求IMEI文件:');
    print('   IMEI: $imei');
    print('   📊 文件数量: ${files.length}');
    if (files.isNotEmpty) {
      final totalSize = files.fold<int>(0, (sum, file) => sum + file.size);
      print('   📦 总大小: ${_formatFileSize(totalSize)}');
      print('   📋 文件列表:');
      for (int i = 0; i < files.length; i++) {
        final file = files[i];
        print('      ${i + 1}. ${file.name} (${_formatFileSize(file.size)}) - ${file.type}');
      }
    } else {
      print('   ❌ 该IMEI没有文件');
    }
    print('   ⏰ 请求时间: ${DateTime.now()}');
    print('   ──────────────────────────────────────');
    
    return files;
  }

  /// 获取所有文件
  List<FileInfo> getAllFiles() {
    final files = _fileMap.values.toList();
    
    // 打印所有文件请求信息
    print('📋 客户端请求所有文件:');
    print('   📊 总文件数: ${files.length}');
    if (files.isNotEmpty) {
      final totalSize = files.fold<int>(0, (sum, file) => sum + file.size);
      print('   📦 总大小: ${_formatFileSize(totalSize)}');
      print('   📱 设备数量: ${_filesByImei.length}');
      print('   📋 文件列表:');
      for (int i = 0; i < files.length; i++) {
        final file = files[i];
        print('      ${i + 1}. ${file.name} (${_formatFileSize(file.size)}) - ${file.type} - IMEI: ${file.imei}');
      }
    } else {
      print('   ❌ 没有文件');
    }
    print('   ⏰ 请求时间: ${DateTime.now()}');
    print('   ──────────────────────────────────────');
    
    return files;
  }

  /// 删除文件
  Future<bool> removeFile(String path) async {
    final fileInfo = _fileMap[path];
    if (fileInfo == null) return false;

    _fileMap.remove(path);
    
    // 从IMEI分组中移除
    final imeiFiles = _filesByImei[fileInfo.imei];
    if (imeiFiles != null) {
      imeiFiles.removeWhere((file) => file.path == path);
      if (imeiFiles.isEmpty) {
        _filesByImei.remove(fileInfo.imei);
      }
    }
    
    // 从文件名分组中移除
    final fileNamePaths = _fileNameToPaths[fileInfo.name];
    if (fileNamePaths != null) {
      fileNamePaths.remove(path);
      if (fileNamePaths.isEmpty) {
        _fileNameToPaths.remove(fileInfo.name);
      }
    }

    return true;
  }

  /// 检查文件是否存在
  bool fileExists(String path) {
    return _fileMap.containsKey(path);
  }

  /// 获取文件统计信息
  Map<String, dynamic> getFileStats() {
    final totalFiles = _fileMap.length;
    final totalSize = _fileMap.values.fold<int>(0, (sum, file) => sum + file.size);
    final deviceCount = _filesByImei.length;

    return {
      'totalFiles': totalFiles,
      'totalSize': totalSize,
      'deviceCount': deviceCount,
      'filesByDevice': _filesByImei.map((imei, files) => 
        MapEntry(imei, {
          'count': files.length,
          'totalSize': files.fold<int>(0, (sum, file) => sum + file.size),
        })
      ),
    };
  }


  /// 根据文件扩展名获取MIME类型
  String _getMimeType(String extension) {
    const mimeTypes = {
      'txt': 'text/plain',
      'html': 'text/html',
      'css': 'text/css',
      'js': 'application/javascript',
      'json': 'application/json',
      'xml': 'application/xml',
      'pdf': 'application/pdf',
      'doc': 'application/msword',
      'docx': 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
      'xls': 'application/vnd.ms-excel',
      'xlsx': 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      'ppt': 'application/vnd.ms-powerpoint',
      'pptx': 'application/vnd.openxmlformats-officedocument.presentationml.presentation',
      'jpg': 'image/jpeg',
      'jpeg': 'image/jpeg',
      'png': 'image/png',
      'gif': 'image/gif',
      'bmp': 'image/bmp',
      'svg': 'image/svg+xml',
      'mp3': 'audio/mpeg',
      'wav': 'audio/wav',
      'mp4': 'video/mp4',
      'avi': 'video/x-msvideo',
      'mov': 'video/quicktime',
      'zip': 'application/zip',
      'rar': 'application/x-rar-compressed',
      '7z': 'application/x-7z-compressed',
    };
    
    return mimeTypes[extension] ?? 'application/octet-stream';
  }

  /// 导出文件列表为JSON
  String exportToJson() {
    final data = {
      'files': _fileMap.values.map((file) => file.toMap()).toList(),
      'stats': getFileStats(),
    };
    return jsonEncode(data);
  }

  /// 从JSON导入文件列表
  Future<bool> importFromJson(String jsonData) async {
    try {
      final data = jsonDecode(jsonData);
      final files = data['files'] as List;
      
      for (final fileData in files) {
        final fileInfo = FileInfo.fromMap(fileData);
        _fileMap[fileInfo.path] = fileInfo;
        
        _filesByImei.putIfAbsent(fileInfo.imei, () => []);
        _filesByImei[fileInfo.imei]!.add(fileInfo);
        
        _fileNameToPaths.putIfAbsent(fileInfo.name, () => []);
        _fileNameToPaths[fileInfo.name]!.add(fileInfo.path);
      }
      
      return true;
    } catch (e) {
      print('导入文件列表失败: $e');
      return false;
    }
  }

  /// 清空所有文件
  void clear() {
    _fileMap.clear();
    _filesByImei.clear();
    _fileNameToPaths.clear();
  }

  /// 格式化文件大小
  String _formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
  }
}
// AIGC END
