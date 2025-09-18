// AIGC START
import 'dart:io';
import 'dart:async';

/// 下载管理器 - 提供单线程和多线程下载功能
class DownloadManager {
  final HttpClient _httpClient = HttpClient();

  /// 单线程下载，支持断点续传
  /// 
  /// [url] 下载URL
  /// [savePath] 保存路径
  /// [onProgress] 进度回调 (已下载字节数, 总字节数)
  /// [resume] 是否支持断点续传，默认true
  /// [headers] 自定义请求头
  Future<bool> downloadSingleThread({
    required String url,
    required String savePath,
    Function(int downloaded, int total)? onProgress,
    bool resume = true,
    Map<String, String>? headers,
  }) async {
    try {
      final file = File(savePath);
      
      // 确保保存目录存在
      final saveDir = Directory(file.parent.path);
      if (!await saveDir.exists()) {
        await saveDir.create(recursive: true);
      }
      
      int startByte = 0;
      if (resume && await file.exists()) {
        startByte = await file.length();
        print('📁 检测到已下载文件，从字节 $startByte 开始续传');
      }

      final request = await _httpClient.getUrl(Uri.parse(url));
      
      // 添加自定义请求头
      if (headers != null) {
        headers.forEach((key, value) {
          request.headers.add(key, value);
        });
      }
      
      // 断点续传
      if (startByte > 0) {
        request.headers.add('Range', 'bytes=$startByte-');
      }

      final response = await request.close();
      
      if (response.statusCode != 200 && response.statusCode != 206) {
        print('❌ 下载失败，状态码: ${response.statusCode}');
        return false;
      }

      final contentLength = response.headers.contentLength;
      final totalSize = contentLength + startByte;
      
      print('📥 开始单线程下载: $url');
      print('📊 文件大小: ${_formatFileSize(totalSize)}');
      if (startByte > 0) {
        print('🔄 断点续传: 已下载 ${_formatFileSize(startByte)}');
      }

      final sink = file.openWrite(mode: startByte > 0 ? FileMode.append : FileMode.write);
      int downloaded = startByte;

      await for (final chunk in response) {
        sink.add(chunk);
        downloaded += chunk.length;
        
        if (onProgress != null) {
          onProgress(downloaded, totalSize);
        }
        
        // 显示进度
        final progress = (downloaded / totalSize * 100).toStringAsFixed(1);
        stdout.write('\r📈 下载进度: $progress% (${_formatFileSize(downloaded)}/${_formatFileSize(totalSize)})');
      }

      await sink.close();
      print('\n✅ 单线程下载完成: $savePath');
      return true;

    } catch (e) {
      print('❌ 单线程下载失败: $e');
      return false;
    }
  }

  /// 多线程下载，支持断点续传
  /// 
  /// [url] 下载URL
  /// [savePath] 保存路径
  /// [threadCount] 线程数量，默认4
  /// [onProgress] 进度回调 (已下载字节数, 总字节数)
  /// [resume] 是否支持断点续传，默认true
  /// [headers] 自定义请求头
  Future<bool> downloadMultiThread({
    required String url,
    required String savePath,
    int threadCount = 4,
    Function(int downloaded, int total)? onProgress,
    bool resume = true,
    Map<String, String>? headers,
  }) async {
    try {
      // 先获取文件大小
      final headRequest = await _httpClient.headUrl(Uri.parse(url));
      
      // 添加自定义请求头
      if (headers != null) {
        headers.forEach((key, value) {
          headRequest.headers.add(key, value);
        });
      }
      
      final headResponse = await headRequest.close();
      
      if (headResponse.statusCode != 200) {
        print('❌ 无法获取文件信息，状态码: ${headResponse.statusCode}');
        return false;
      }

      final fileSize = headResponse.headers.contentLength;
      if (fileSize == 0) {
        print('❌ 文件大小为0');
        return false;
      }

      print('📥 开始多线程下载: $url');
      print('📊 文件大小: ${_formatFileSize(fileSize)}');
      print('🧵 线程数: $threadCount');

      // 确保保存目录存在
      final saveFile = File(savePath);
      final saveDir = Directory(saveFile.parent.path);
      if (!await saveDir.exists()) {
        await saveDir.create(recursive: true);
      }

      // 检查断点续传
      int startByte = 0;
      if (resume && await saveFile.exists()) {
        startByte = await saveFile.length();
        if (startByte >= fileSize) {
          print('✅ 文件已完整下载');
          return true;
        }
        print('🔄 断点续传: 已下载 ${_formatFileSize(startByte)}');
      }

      final chunkSize = ((fileSize - startByte) / threadCount).ceil();
      final tempDir = Directory('${savePath}_temp');
      
      // 清理旧的临时文件
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
      await tempDir.create();

      // 创建下载任务
      final futures = <Future>[];
      final progressList = List<int>.filled(threadCount, 0);
      
      for (int i = 0; i < threadCount; i++) {
        final chunkStart = startByte + (i * chunkSize);
        final chunkEnd = (startByte + ((i + 1) * chunkSize) - 1).clamp(0, fileSize - 1);
        final tempFile = File('${tempDir.path}/chunk_$i');
        
        // 如果这个块已经下载完成，跳过
        if (chunkStart >= fileSize) break;
        
        futures.add(_downloadChunk(
          url: url,
          start: chunkStart,
          end: chunkEnd,
          tempFile: tempFile,
          headers: headers,
          onProgress: (downloaded) {
            progressList[i] = downloaded;
            if (onProgress != null) {
              final totalDownloaded = startByte + progressList.reduce((a, b) => a + b);
              onProgress(totalDownloaded, fileSize);
            }
          },
        ));
      }

      // 等待所有线程完成
      await Future.wait(futures);

      // 合并文件块
      print('🔗 合并文件块...');
      final outputFile = File(savePath);
      final sink = outputFile.openWrite(mode: startByte > 0 ? FileMode.append : FileMode.write);
      
      for (int i = 0; i < threadCount; i++) {
        final chunkFile = File('${tempDir.path}/chunk_$i');
        if (await chunkFile.exists()) {
          await sink.addStream(chunkFile.openRead());
        }
      }
      
      await sink.close();
      
      // 清理临时文件
      await tempDir.delete(recursive: true);
      
      print('✅ 多线程下载完成: $savePath');
      return true;

    } catch (e) {
      print('❌ 多线程下载失败: $e');
      return false;
    }
  }

  /// 下载文件块
  Future<void> _downloadChunk({
    required String url,
    required int start,
    required int end,
    required File tempFile,
    Map<String, String>? headers,
    required Function(int) onProgress,
  }) async {
    try {
      final request = await _httpClient.getUrl(Uri.parse(url));
      request.headers.add('Range', 'bytes=$start-$end');
      
      // 添加自定义请求头
      if (headers != null) {
        headers.forEach((key, value) {
          request.headers.add(key, value);
        });
      }
      
      final response = await request.close();
      if (response.statusCode != 206) {
        throw Exception('分块下载失败，状态码: ${response.statusCode}');
      }

      final sink = tempFile.openWrite();
      int downloaded = 0;
      
      await for (final chunk in response) {
        sink.add(chunk);
        downloaded += chunk.length;
        onProgress(downloaded);
      }
      
      await sink.close();
    } catch (e) {
      print('❌ 分块下载失败: $e');
      rethrow;
    }
  }

  /// 格式化文件大小
  String _formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
  }

  /// 关闭HTTP客户端
  void close() {
    _httpClient.close();
  }
}
// AIGC END
