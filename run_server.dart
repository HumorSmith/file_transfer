// AIGC START
import 'dart:io';
import 'lib/multithread_breakpoint.dart';

/// 快速启动服务器脚本
void main() async {
  print('🚀 快速启动多线程断点续传文件服务器\n');

  final server = MultithreadBreakpoint();

  // 启动服务器
  await server.startServer(port: 8080, host: 'localhost');

  // 保持运行
  print('\n⏳ 服务器运行中，按 Ctrl+C 停止...');
  ProcessSignal.sigint.watch().listen((_) async {
    await server.stopServer();
    exit(0);
  });

  await Future.delayed(Duration(days: 365));
}
// AIGC END
