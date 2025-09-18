// AIGC START
import 'dart:io';
import 'file_transfer/server/http_file_manager.dart';
import 'file_transfer/server/http_file_server.dart';
import 'file_info.dart';

/// 多线程断点续传文件服务器集成类
class MultithreadBreakpoint {
  static final MultithreadBreakpoint _instance = MultithreadBreakpoint._internal();
  factory MultithreadBreakpoint() => _instance;
  MultithreadBreakpoint._internal();

  final HttpFileServer _server = HttpFileServer();
  final HttpFileManager _fileManager = HttpFileServer().fileManager;

  /// 启动文件服务器并添加示例文件
  Future<bool> startServer({
    int port = 8080,
    String host = '0.0.0.0',
    List<String>? customFiles,
  }) async {
    try {
      // 启动HTTP服务器
      final serverStarted = await _server.start(port: port, host: host);
      if (!serverStarted) {
        print('服务器启动失败');
        return false;
      }

      print('🚀 HTTP文件服务器已启动');
      print('📡 访问地址: http://$host:$port');
      print('📋 文件列表: http://$host:$port/');
      print('📊 统计信息: http://$host:$port/stats');

      // 添加示例文件
      await _addSampleFiles(customFiles);

      // 显示服务器信息
      _displayServerInfo();

      return true;
    } catch (e) {
      print('启动服务器时发生错误: $e');
      return false;
    }
  }

  /// 添加示例文件
  Future<void> _addSampleFiles(List<String>? customFiles) async {
    print('\n📁 正在添加文件...');

    // 默认示例文件列表
    final defaultFiles = [
      '/System/Library/CoreServices/SystemVersion.plist', // macOS系统文件
      '/etc/hosts', // 系统hosts文件
      '/usr/share/dict/words', // 系统词典文件
      '/System/Library/LaunchDaemons/com.apple.syspolicyd.plist', // 系统守护进程文件
    ];

    final filesToAdd = customFiles ?? defaultFiles;
    int successCount = 0;

    for (int i = 0; i < filesToAdd.length; i++) {
      final filePath = filesToAdd[i];
      final imei = 'device_${i + 1}_imei_${DateTime.now().millisecondsSinceEpoch}';
      
      try {
        final success = await _fileManager.addFile(filePath, imei);
        if (success) {
          final fileInfo = _fileManager.getFileByPath(filePath);
          if (fileInfo != null) {
            print('✅ 已添加: ${fileInfo.name} (${_formatFileSize(fileInfo.size)})');
            print('   URI: ${fileInfo.uri}');
            print('   IMEI: ${fileInfo.imei}');
            successCount++;
          }
        } else {
          print('❌ 添加失败: $filePath (文件不存在或无权限)');
        }
      } catch (e) {
        print('❌ 添加文件时出错: $filePath - $e');
      }
    }

    print('\n📊 文件添加完成: $successCount/${filesToAdd.length} 个文件成功添加');
  }

  /// 显示服务器信息
  void _displayServerInfo() {
    final stats = _fileManager.getFileStats();
    print('\n📈 服务器统计信息:');
    print('   总文件数: ${stats['totalFiles']}');
    print('   总大小: ${_formatFileSize(stats['totalSize'])}');
    print('   设备数量: ${stats['deviceCount']}');
    
    print('\n🔗 API接口:');
    print('   GET  /                    - 获取文件列表');
    print('   GET  /file/{path}         - 通过路径下载文件');
    print('   GET  /name/{filename}     - 通过文件名下载文件');
    print('   GET  /name/{filename}?all=true - 获取所有同名文件');
    print('   GET  /file/{path}?threads=4 - 多线程下载');
    print('   HEAD /file/{path}         - 获取文件信息');
    print('   POST /add-file            - 添加文件');
    print('   POST /remove-file         - 删除文件');
    print('   GET  /stats               - 获取统计信息');
    
    print('\n💡 使用示例:');
    print('   # 通过路径下载文件');
    print('   curl http://localhost:${_server.port}/file/test_files/small.txt');
    print('   # 通过文件名下载文件');
    print('   curl http://localhost:${_server.port}/name/small.txt');
    print('   # 断点续传下载');
    print('   curl -H "Range: bytes=0-1023" http://localhost:${_server.port}/file/test_files/small.txt');
    print('   # 多线程下载');
    print('   curl http://localhost:${_server.port}/file/test_files/large.txt?threads=4');
  }

  /// 添加单个文件
  Future<bool> addFile(String filePath, String imei) async {
    return await _fileManager.addFile(filePath, imei);
  }

  /// 删除文件
  Future<bool> removeFile(String path) async {
    return await _fileManager.removeFile(path);
  }

  /// 获取所有文件
  List<FileInfo> getAllFiles() {
    return _fileManager.getAllFiles();
  }

  /// 获取文件统计信息
  Map<String, dynamic> getStats() {
    return _fileManager.getFileStats();
  }

  /// 停止服务器
  Future<void> stopServer() async {
    await _server.stop();
    print('🛑 服务器已停止');
  }

  /// 检查服务器是否运行
  bool get isRunning => _server.isRunning;

  /// 获取服务器端口
  int? get port => _server.port;

  /// 格式化文件大小
  String _formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
  }

  /// 创建测试文件（用于演示）
  Future<void> createTestFiles() async {
    print('\n🧪 创建测试文件...');
    
    // 在当前工程目录下创建test_files文件夹
    final testDir = Directory('test_files');
    if (!await testDir.exists()) {
      await testDir.create(recursive: true);
    }

    // 创建几个不同大小的测试文件
    final testFiles = [
      {'name': 'small.txt', 'size': 1024, 'content': 'A' * 1024},
      {'name': 'medium.txt', 'size': 1024 * 100, 'content': 'B' * (1024 * 100)},
      {'name': 'large.txt', 'size': 1024 * 1024, 'content': 'C' * (1024 * 1024)},
      {'name': 'data.json', 'size': 2048, 'content': '{"test": "data", "number": 123, "array": [1,2,3]}'},
    ];

    for (final fileInfo in testFiles) {
      final file = File('${testDir.path}/${fileInfo['name']}');
      await file.create();
      await file.writeAsString(fileInfo['content'] as String);
      
      final imei = 'test_device_${DateTime.now().millisecondsSinceEpoch}';
      // 使用相对路径添加文件
      final success = await _fileManager.addFile(file.path, imei);
      
      if (success) {
        print('✅ 创建测试文件: ${fileInfo['name']} (${_formatFileSize(fileInfo['size'] as int)})');
        print('   📍 文件路径: ${file.path}');
        print('   📱 设备IMEI: $imei');
      }
    }
    
    print('\n📁 测试文件已创建在: ${testDir.absolute.path}');
  }
}
// AIGC END