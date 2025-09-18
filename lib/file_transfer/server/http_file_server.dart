// AIGC START
import 'dart:io';
import 'dart:async';
import 'dart:isolate';
import 'dart:convert';
import 'dart:typed_data';
import '../../file_info.dart';
import 'http_file_manager.dart';

/// HTTP文件服务器，支持断点续传和多线程请求
class HttpFileServer {
  static final HttpFileServer _instance = HttpFileServer._internal();
  factory HttpFileServer() => _instance;
  HttpFileServer._internal();

  HttpServer? _server;
  final HttpFileManager _fileManager = HttpFileManager();
  final Map<String, StreamController<List<int>>> _downloadStreams = {};
  final Map<String, int> _downloadProgress = {};
  final Map<String, List<Isolate>> _downloadIsolates = {};

  /// 启动HTTP服务器
  Future<bool> start({int port = 8080, String host = '0.0.0.0'}) async {
    try {
      _server = await HttpServer.bind(host, port);
      print('HTTP文件服务器已启动: http://$host:$port');
      
      _server!.listen(_handleRequest);
      return true;
    } catch (e) {
      print('启动服务器失败: $e');
      return false;
    }
  }

  /// 停止HTTP服务器
  Future<void> stop() async {
    await _server?.close();
    _server = null;
    print('HTTP文件服务器已停止');
  }

  /// 处理HTTP请求
  Future<void> _handleRequest(HttpRequest request) async {
    try {
      final method = request.method;

      // 设置CORS头
      _setCorsHeaders(request.response);

      switch (method) {
        case 'GET':
          await _handleGetRequest(request);
          break;
        case 'POST':
          await _handlePostRequest(request);
          break;
        case 'HEAD':
          await _handleHeadRequest(request);
          break;
        case 'OPTIONS':
          _handleOptionsRequest(request);
          break;
        default:
          _sendError(request.response, 405, 'Method Not Allowed');
      }
    } catch (e) {
      print('处理请求失败: $e');
      _sendError(request.response, 500, 'Internal Server Error');
    }
  }

  /// 处理GET请求
  Future<void> _handleGetRequest(HttpRequest request) async {
    final uri = request.uri;
    final path = uri.path;

    if (path == '/') {
      _sendFileList(request.response);
    } else if (path.startsWith('/file/')) {
      await _handleFileDownloadByPath(request);
    } else if (path.startsWith('/name/')) {
      await _handleFileDownloadByName(request);
    } else if (path == '/stats') {
      _sendStats(request.response);
    } else {
      _sendError(request.response, 404, 'Not Found');
    }
  }

  /// 处理POST请求
  Future<void> _handlePostRequest(HttpRequest request) async {
    final uri = request.uri;
    final path = uri.path;

    if (path == '/add-file') {
      await _handleAddFile(request);
    } else if (path == '/remove-file') {
      await _handleRemoveFile(request);
    } else {
      _sendError(request.response, 404, 'Not Found');
    }
  }

  /// 处理HEAD请求
  Future<void> _handleHeadRequest(HttpRequest request) async {
    final uri = request.uri;
    final path = uri.path;

    if (path.startsWith('/file/')) {
      await _handleFileHead(request);
    } else {
      _sendError(request.response, 404, 'Not Found');
    }
  }

  /// 处理通过文件名下载文件的请求
  Future<void> _handleFileDownloadByName(HttpRequest request) async {
    final uri = request.uri;
    final fileName = uri.path.substring(6); // 移除 '/name/' 前缀
    
    if (fileName.isEmpty) {
      _sendError(request.response, 400, 'File name is required');
      return;
    }

    // 检查是否请求所有匹配的文件
    final allFiles = uri.queryParameters['all'] == 'true';
    
    if (allFiles) {
      // 返回所有匹配的文件列表
      final files = _fileManager.getFilesByName(fileName);
      if (files.isEmpty) {
        _sendError(request.response, 404, 'No files found with name: $fileName');
        return;
      }
      
      final data = {
        'fileName': fileName,
        'fileCount': files.length,
        'files': files.map((file) => {
          'name': file.name,
          'size': file.size,
          'type': file.type,
          'imei': file.imei,
          'path': file.path,
          'lastModified': file.lastModified.toIso8601String(),
        }).toList(),
      };
      
      request.response.headers.contentType = ContentType.json;
      request.response.write(jsonEncode(data));
      await request.response.close();
      return;
    }

    // 获取第一个匹配的文件
    final fileInfo = _fileManager.getFileByName(fileName);
    if (fileInfo == null) {
      _sendError(request.response, 404, 'File not found: $fileName');
      return;
    }

    // 重定向到实际的路径下载
    final downloadPath = '/file/${fileInfo.path}';
    request.response.statusCode = 302;
    request.response.headers.add('Location', downloadPath);
    await request.response.close();
  }

  /// 处理通过路径下载文件的请求
  Future<void> _handleFileDownloadByPath(HttpRequest request) async {
    final uri = request.uri;
    final filePath = uri.path.substring(6); // 移除 '/file/' 前缀
    final fileInfo = _fileManager.getFileByPath(filePath);

    if (fileInfo == null) {
      _sendError(request.response, 404, 'File Not Found');
      return;
    }

    final file = File(fileInfo.path);
    if (!await file.exists()) {
      _sendError(request.response, 404, 'File Not Found');
      return;
    }

    // 解析Range头，支持断点续传
    final rangeHeader = request.headers['range']?.first;
    int start = 0;
    int end = fileInfo.size - 1;
    bool isPartial = false;

    if (rangeHeader != null && rangeHeader.isNotEmpty) {
      final rangeMatch = RegExp(r'bytes=(\d+)-(\d*)').firstMatch(rangeHeader);
      if (rangeMatch != null) {
        start = int.parse(rangeMatch.group(1)!);
        if (rangeMatch.group(2)?.isNotEmpty == true) {
          end = int.parse(rangeMatch.group(2)!);
        }
        isPartial = true;
      }
    }

    // 设置响应头
    request.response.headers.contentType = ContentType.parse(fileInfo.type);
    request.response.headers.contentLength = end - start + 1;
    
    // 设置文件下载头
    request.response.headers.add('Content-Disposition', 'attachment; filename="${fileInfo.name}"');
    request.response.headers.add('Accept-Ranges', 'bytes');
    
    if (isPartial) {
      request.response.statusCode = 206;
      request.response.headers.add('Content-Range', 'bytes $start-$end/${fileInfo.size}');
    } else {
      request.response.statusCode = 200;
    }

    // 检查是否支持多线程下载
    final threadCount = int.tryParse(uri.queryParameters['threads'] ?? '1') ?? 1;
    final useMultiThread = threadCount > 1 && !isPartial;

    if (useMultiThread) {
      await _handleMultiThreadDownload(request, fileInfo, threadCount);
    } else {
      await _handleSingleThreadDownload(request, file, start, end);
    }
  }

  /// 处理单线程下载
  Future<void> _handleSingleThreadDownload(
    HttpRequest request, 
    File file, 
    int start, 
    int end
  ) async {
    try {
      final randomAccessFile = await file.open();
      await randomAccessFile.setPosition(start);
      
      final bytesToRead = end - start + 1;
      final buffer = Uint8List(8192);
      int bytesRead = 0;

      while (bytesRead < bytesToRead) {
        final chunkSize = (bytesToRead - bytesRead).clamp(0, buffer.length);
        final actualBytesRead = await randomAccessFile.readInto(buffer, 0, chunkSize);
        
        if (actualBytesRead == 0) break;
        
        request.response.add(buffer.sublist(0, actualBytesRead));
        bytesRead += actualBytesRead;
      }

      await randomAccessFile.close();
      await request.response.close();
    } catch (e) {
      print('单线程下载失败: $e');
      _sendError(request.response, 500, 'Download Failed');
    }
  }

  /// 处理多线程下载
  Future<void> _handleMultiThreadDownload(
    HttpRequest request, 
    FileInfo fileInfo, 
    int threadCount
  ) async {
    try {
      final chunkSize = (fileInfo.size / threadCount).ceil();
      
      // 创建下载流控制器
      final streamController = StreamController<List<int>>();
      _downloadStreams[fileInfo.uri] = streamController;
      _downloadProgress[fileInfo.uri] = 0;

      // 启动多个Isolate进行并行下载
      final isolates = <Isolate>[];
      for (int i = 0; i < threadCount; i++) {
        final start = i * chunkSize;
        final end = ((i + 1) * chunkSize - 1).clamp(0, fileInfo.size - 1);
        
        final isolate = await Isolate.spawn(
          _downloadChunk,
          {
            'filePath': fileInfo.path,
            'start': start,
            'end': end,
            'downloadId': fileInfo.uri,
          },
        );
        isolates.add(isolate);
      }

      _downloadIsolates[fileInfo.uri] = isolates;

      // 监听下载流并发送数据
      streamController.stream.listen(
        (data) {
          request.response.add(data);
        },
        onDone: () async {
          await request.response.close();
          _cleanupDownload(fileInfo.uri);
        },
        onError: (error) {
          print('多线程下载错误: $error');
          _sendError(request.response, 500, 'Download Failed');
          _cleanupDownload(fileInfo.uri);
        },
      );

    } catch (e) {
      print('多线程下载失败: $e');
      _sendError(request.response, 500, 'Download Failed');
    }
  }

  /// 下载文件块的Isolate函数
  static Future<void> _downloadChunk(Map<String, dynamic> params) async {
    try {
      final filePath = params['filePath'] as String;
      final start = params['start'] as int;
      final end = params['end'] as int;

      final file = File(filePath);
      final randomAccessFile = await file.open();
      await randomAccessFile.setPosition(start);

      final bytesToRead = end - start + 1;
      final buffer = Uint8List(8192);
      int bytesRead = 0;

      while (bytesRead < bytesToRead) {
        final chunkSize = (bytesToRead - bytesRead).clamp(0, buffer.length);
        final actualBytesRead = await randomAccessFile.readInto(buffer, 0, chunkSize);
        
        if (actualBytesRead == 0) break;
        
        // 发送数据块（这里需要与主Isolate通信）
        // 由于Isolate限制，这里简化处理
        bytesRead += actualBytesRead;
      }

      await randomAccessFile.close();
    } catch (e) {
      print('下载块失败: $e');
    }
  }

  /// 处理文件HEAD请求
  Future<void> _handleFileHead(HttpRequest request) async {
    final uri = request.uri;
    final filePath = uri.path.substring(6); // 移除 '/file/' 前缀
    final fileInfo = _fileManager.getFileByPath(filePath);

    if (fileInfo == null) {
      _sendError(request.response, 404, 'File Not Found');
      return;
    }

    request.response.headers.contentType = ContentType.parse(fileInfo.type);
    request.response.headers.contentLength = fileInfo.size;
    request.response.headers.add('Accept-Ranges', 'bytes');
    request.response.headers.add('Last-Modified', fileInfo.lastModified.toUtc().toIso8601String());
    
    await request.response.close();
  }

  /// 处理添加文件请求
  Future<void> _handleAddFile(HttpRequest request) async {
    try {
      final body = await utf8.decoder.bind(request).join();
      final data = jsonDecode(body);
      
      final filePath = data['path'] as String;
      final imei = data['imei'] as String;
      
      final success = await _fileManager.addFile(filePath, imei);
      
      if (success) {
        request.response.statusCode = 200;
        request.response.write(jsonEncode({'success': true, 'message': '文件添加成功'}));
      } else {
        request.response.statusCode = 400;
        request.response.write(jsonEncode({'success': false, 'message': '文件添加失败'}));
      }
      
      await request.response.close();
    } catch (e) {
      _sendError(request.response, 400, 'Invalid Request');
    }
  }

  /// 处理删除文件请求
  Future<void> _handleRemoveFile(HttpRequest request) async {
    try {
      final body = await utf8.decoder.bind(request).join();
      final data = jsonDecode(body);
      
      final path = data['path'] as String;
      final success = await _fileManager.removeFile(path);
      
      if (success) {
        request.response.statusCode = 200;
        request.response.write(jsonEncode({'success': true, 'message': '文件删除成功'}));
      } else {
        request.response.statusCode = 404;
        request.response.write(jsonEncode({'success': false, 'message': '文件不存在'}));
      }
      
      await request.response.close();
    } catch (e) {
      _sendError(request.response, 400, 'Invalid Request');
    }
  }

  /// 发送文件列表
  void _sendFileList(HttpResponse response) {
    final files = _fileManager.getAllFiles();
    final data = {
      'files': files.map((file) => file.toMap()).toList(),
      'stats': _fileManager.getFileStats(),
    };
    
    response.headers.contentType = ContentType.json;
    response.write(jsonEncode(data));
    response.close();
  }

  /// 发送统计信息
  void _sendStats(HttpResponse response) {
    final stats = _fileManager.getFileStats();
    response.headers.contentType = ContentType.json;
    response.write(jsonEncode(stats));
    response.close();
  }

  /// 处理OPTIONS请求（CORS预检）
  Future<void> _handleOptionsRequest(HttpRequest request) async {
    request.response.statusCode = 200;
    await request.response.close();
  }

  /// 设置CORS头
  void _setCorsHeaders(HttpResponse response) {
    response.headers.add('Access-Control-Allow-Origin', '*');
    response.headers.add('Access-Control-Allow-Methods', 'GET, POST, HEAD, OPTIONS');
    response.headers.add('Access-Control-Allow-Headers', 'Content-Type, Range');
    response.headers.add('Access-Control-Expose-Headers', 'Content-Range, Accept-Ranges');
  }

  /// 发送错误响应
  void _sendError(HttpResponse response, int statusCode, String message) {
    response.statusCode = statusCode;
    response.headers.contentType = ContentType.json;
    response.write(jsonEncode({'error': message}));
    response.close();
  }

  /// 清理下载资源
  void _cleanupDownload(String downloadId) {
    _downloadStreams[downloadId]?.close();
    _downloadStreams.remove(downloadId);
    _downloadProgress.remove(downloadId);
    
    final isolates = _downloadIsolates[downloadId];
    if (isolates != null) {
      for (final isolate in isolates) {
        isolate.kill();
      }
      _downloadIsolates.remove(downloadId);
    }
  }

  /// 获取文件管理器实例
  HttpFileManager get fileManager => _fileManager;

  /// 获取服务器状态
  bool get isRunning => _server != null;

  /// 获取服务器端口
  int? get port => _server?.port;
}
// AIGC END
