// AIGC START
import 'dart:io';
import '../../multithread_breakpoint.dart';

/// 使用示例：启动多线程断点续传文件服务器
void main() async {
  print('🚀 启动多线程断点续传文件服务器...\n');

  // 创建服务器实例
  final server = MultithreadBreakpoint();

  try {
    // 创建测试文件
    await server.createTestFiles();

    // 启动服务器
    final success = await server.startServer(
      port: 8080,
      host: 'localhost',
      // 可以指定自定义文件列表
      // customFiles: [
      //   '/path/to/your/file1.txt',
      //   '/path/to/your/file2.pdf',
      //   '/path/to/your/file3.jpg',
      // ],
    );

    if (!success) {
      print('❌ 服务器启动失败');
      exit(1);
    }

    print('\n🎉 服务器启动成功！');
    print('📱 现在可以通过以下方式访问：');
    print('   - 浏览器访问: http://localhost:8080');
    print('   - 文件列表: http://localhost:8080/');
    print('   - 统计信息: http://localhost:8080/stats');
    
    print('\n💡 测试命令：');
    print('   # 获取文件列表');
    print('   curl http://localhost:8080/');
    print('   # 下载文件（替换{uri}为实际URI）');
    print('   curl http://localhost:8080/file/{uri}');
    print('   # 断点续传下载');
    print('   curl -H "Range: bytes=0-1023" http://localhost:8080/file/{uri}');
    print('   # 多线程下载');
    print('   curl http://localhost:8080/file/{uri}?threads=4');

    // 监听退出信号
    ProcessSignal.sigint.watch().listen((signal) async {
      print('\n\n🛑 收到退出信号，正在停止服务器...');
      await server.stopServer();
      exit(0);
    });

    // 保持程序运行
    print('\n⏳ 服务器运行中，按 Ctrl+C 停止...');
    await Future.delayed(Duration(days: 365));

  } catch (e) {
    print('❌ 发生错误: $e');
    await server.stopServer();
    exit(1);
  }
}
// AIGC END
