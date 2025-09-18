# Flutter HTTP文件服务器

一个纯Flutter实现的HTTP文件服务器，支持断点续传和多线程下载。

## 功能特性

- ✅ **断点续传**: 支持HTTP Range请求，可以从指定位置继续下载
- ✅ **多线程下载**: 支持多线程并行下载，提高下载速度
- ✅ **文件管理**: 完整的文件信息管理，包括路径、名称、URI、大小、类型、IMEI等
- ✅ **CORS支持**: 支持跨域请求
- ✅ **RESTful API**: 提供完整的REST API接口

## 项目结构

```
lib/
├── file_info.dart              # 文件信息类
├── server/
│   ├── http_file_manager.dart  # 文件管理器
│   └── http_file_server.dart   # HTTP文件服务器
└── client/
    └── download_manager.dart   # 客户端下载管理器
```

## 核心类说明

### FileInfo
文件信息类，包含以下字段：
- `path`: 文件路径
- `name`: 文件名
- `uri`: 文件URI
- `size`: 文件大小（字节）
- `type`: 文件MIME类型
- `imei`: 设备IMEI
- `lastModified`: 最后修改时间
- `createdAt`: 创建时间

### HttpFileManager
文件管理器，负责：
- 添加/删除文件
- 按URI或路径查找文件
- 按IMEI分组管理文件
- 导出/导入文件列表
- 获取文件统计信息

### HttpFileServer
HTTP文件服务器，提供：
- HTTP服务器功能
- 断点续传支持
- 多线程下载
- RESTful API接口

## API接口

### 获取文件列表
```
GET /
```
返回所有文件列表和统计信息。

### 下载文件
```
GET /file/{uri}
```
下载指定文件。

#### 断点续传
```
GET /file/{uri}
Range: bytes=start-end
```

#### 多线程下载
```
GET /file/{uri}?threads=4
```

### 获取文件信息
```
HEAD /file/{uri}
```
获取文件元信息，不下载文件内容。

### 添加文件
```
POST /add-file
Content-Type: application/json

{
  "path": "/path/to/file.txt",
  "imei": "device_imei_123"
}
```

### 删除文件
```
POST /remove-file
Content-Type: application/json

{
  "uri": "/file/123456"
}
```

### 获取统计信息
```
GET /stats
```
返回文件统计信息。

## 使用示例

```dart
import 'lib/server/http_file_server.dart';

void main() async {
  // 创建服务器实例
  final server = HttpFileServer();
  
  // 启动服务器
  await server.start(port: 8080);
  
  // 添加文件
  final fileManager = server.fileManager;
  await fileManager.addFile('/path/to/file.txt', 'device_imei_123');
  
  // 获取文件列表
  final files = fileManager.getAllFiles();
  print('文件数量: ${files.length}');
}
```

## 客户端使用

### 断点续传下载
```dart
import 'dart:io';

void downloadWithResume(String url, String savePath) async {
  final file = File(savePath);
  int startByte = 0;
  
  if (await file.exists()) {
    startByte = await file.length();
  }
  
  final request = await HttpClient().getUrl(Uri.parse(url));
  request.headers.add('Range', 'bytes=$startByte-');
  
  final response = await request.close();
  final sink = file.openWrite(mode: FileMode.append);
  
  await response.pipe(sink);
  await sink.close();
}
```

### 多线程下载
```dart
void downloadMultiThread(String url, String savePath, int threadCount) async {
  // 先获取文件大小
  final headRequest = await HttpClient().headUrl(Uri.parse(url));
  final headResponse = await headRequest.close();
  final fileSize = int.parse(headResponse.headers.contentLength.toString());
  
  final chunkSize = (fileSize / threadCount).ceil();
  final futures = <Future>[];
  
  for (int i = 0; i < threadCount; i++) {
    final start = i * chunkSize;
    final end = ((i + 1) * chunkSize - 1).clamp(0, fileSize - 1);
    
    futures.add(_downloadChunk(url, savePath, start, end, i));
  }
  
  await Future.wait(futures);
}
```

## 安装依赖

```bash
flutter pub get
```

## 运行示例

```bash
dart example_usage.dart
```

## 注意事项

1. 多线程下载功能在Flutter中受到Isolate限制，实际实现可能需要调整
2. 文件路径必须是绝对路径
3. 服务器默认绑定到所有网络接口(0.0.0.0)，生产环境请谨慎使用
4. 建议在生产环境中添加身份验证和访问控制

## 许可证

MIT License