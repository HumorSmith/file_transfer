// AIGC START
import 'dart:io';
import 'dart:async';
import 'dart:convert';
import '../client/download_manager.dart';

/// 客户端下载管理器 - 使用通用DownloadManager
class ClientDownloadManager {
  final String baseUrl;
  final DownloadManager _downloadManager = DownloadManager();
  final HttpClient _httpClient = HttpClient();

  ClientDownloadManager({required this.baseUrl});

  /// 单线程下载文件
  Future<bool> downloadFile({
    required String filePath,
    required String savePath,
    Function(int downloaded, int total)? onProgress,
    bool resume = true,
  }) async {
    final url = '$baseUrl/file/$filePath';
    print('GET $url');
    
    return await _downloadManager.downloadSingleThread(
      url: url,
      savePath: savePath,
      onProgress: onProgress,
      resume: resume,
    );
  }

  /// 多线程下载文件
  Future<bool> downloadFileMultiThread({
    required String filePath,
    required String savePath,
    int threadCount = 4,
    Function(int downloaded, int total)? onProgress,
  }) async {
    final url = '$baseUrl/file/$filePath';
    
    return await _downloadManager.downloadMultiThread(
      url: url,
      savePath: savePath,
      threadCount: threadCount,
      onProgress: onProgress,
      resume: true,
    );
  }

  /// 通过文件名下载文件
  Future<bool> downloadFileByName({
    required String fileName,
    required String savePath,
    Function(int downloaded, int total)? onProgress,
    bool resume = true,
  }) async {
    try {
      // 先通过文件名获取文件信息
      final nameRequest = await _httpClient.getUrl(Uri.parse('$baseUrl/name/$fileName'));
      final nameResponse = await nameRequest.close();
      
      if (nameResponse.statusCode == 302) {
        // 重定向到实际文件路径
        final location = nameResponse.headers['location']?.first;
        if (location != null) {
          final filePath = location.replaceFirst('/file/', '');
          return await downloadFile(
            filePath: filePath,
            savePath: savePath,
            onProgress: onProgress,
            resume: resume,
          );
        }
      }
      
      print('❌ 无法通过文件名找到文件: $fileName');
      return false;
      
    } catch (e) {
      print('❌ 通过文件名下载失败: $e');
      return false;
    }
  }

  /// 获取文件列表
  Future<Map<String, dynamic>?> getFileList() async {
    try {
      final request = await _httpClient.getUrl(Uri.parse('$baseUrl/'));
      final response = await request.close();
      
      if (response.statusCode == 200) {
        final body = await response.transform(utf8.decoder).join();
        return jsonDecode(body);
      }
      
      return null;
    } catch (e) {
      print('❌ 获取文件列表失败: $e');
      return null;
    }
  }

  /// 获取服务器统计信息
  Future<Map<String, dynamic>?> getServerStats() async {
    try {
      final request = await _httpClient.getUrl(Uri.parse('$baseUrl/stats'));
      final response = await request.close();
      
      if (response.statusCode == 200) {
        final body = await response.transform(utf8.decoder).join();
        return jsonDecode(body);
      }
      
      return null;
    } catch (e) {
      print('❌ 获取服务器统计失败: $e');
      return null;
    }
  }

  /// 关闭HTTP客户端
  void close() {
    _downloadManager.close();
    _httpClient.close();
  }
}

/// 客户端使用示例
void main() async {
  print('🚀 客户端下载程序示例\n');

  final downloadManager = ClientDownloadManager(baseUrl: 'http://localhost:8080');

  try {
    // 获取文件列表
    print('📋 获取文件列表...');
    final fileList = await downloadManager.getFileList();
    if (fileList != null) {
      final files = fileList['files'] as List;
      print('📁 可用文件:');
      for (int i = 0; i < files.length; i++) {
        final file = files[i];
        print('   ${i + 1}. ${file['name']} (${_formatFileSize(file['size'])})');
      }
    }

    // 获取服务器统计
    print('\n📊 服务器统计:');
    final stats = await downloadManager.getServerStats();
    if (stats != null) {
      print('   总文件数: ${stats['totalFiles']}');
      print('   总大小: ${_formatFileSize(stats['totalSize'])}');
      print('   设备数量: ${stats['deviceCount']}');
    }

    // 示例1: 单线程下载
    print('\n📥 示例1: 单线程下载');
    await downloadManager.downloadFile(
      filePath: 'test_files/small.txt',
      savePath: 'downloads/small.txt',
      onProgress: (downloaded, total) {
        print("downloaded = $downloaded  total = $total");
      },
    );

    // 示例2: 多线程下载
    print('\n📥 示例2: 多线程下载');
    await downloadManager.downloadFileMultiThread(
      filePath: 'test_files/large.txt',
      savePath: 'downloads/large.txt',
      threadCount: 4,
      onProgress: (downloaded, total) {
        // 进度回调
      },
    );

    // 示例3: 通过文件名下载
    print('\n📥 示例3: 通过文件名下载');
    await downloadManager.downloadFileByName(
      fileName: 'data.json',
      savePath: 'downloads/data.json',
    );

    // 示例4: 断点续传
    print('\n📥 示例4: 断点续传');
    await downloadManager.downloadFile(
      filePath: 'test_files/medium.txt',
      savePath: 'downloads/medium.txt',
      resume: true,
    );

  } catch (e) {
    print('❌ 发生错误: $e');
  } finally {
    downloadManager.close();
  }
}

/// 格式化文件大小（全局函数）
String _formatFileSize(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
  if (bytes < 1024 * 1024 * 1024) return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
}
// AIGC END
