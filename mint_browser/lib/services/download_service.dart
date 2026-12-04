import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import '../data/models/models.dart';
import '../data/repositories/repositories.dart';

/// Download manager backed by Dio.
/// - Progress is persisted to Hive so history survives restarts.
/// - Pause: cancels the transfer but keeps the partial file; Resume uses an
///   HTTP Range request and appends. Servers without Range support restart
///   from zero (documented limitation of plain HTTP resume).
class DownloadService extends StateNotifier<List<DownloadItem>> {
  DownloadService(this._repo) : super([]) { state = _repo.all(); }
  final DownloadRepository _repo;
  final _dio = Dio();
  final _tokens = <String, CancelToken>{};

  Future<Directory> _dir() async {
    Directory? base = await getExternalStorageDirectory();
    base ??= await getApplicationDocumentsDirectory();
    final dir = Directory('${base.path}/MintDownloads');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  String _safeName(String name) =>
      name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_').trim().isEmpty ? 'download' : name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');

  Future<void> start(String url, {String? suggestedName, String? userAgent, String? cookies}) async {
    // Storage permission only matters on old Android versions; scoped
    // storage (app-specific dir) needs none on Android 10+.
    if (Platform.isAndroid) {
      final sdk = await _androidSdk();
      if (sdk != null && sdk < 29) await Permission.storage.request();
    }
    final dir = await _dir();
    var name = _safeName(suggestedName ?? Uri.tryParse(url)?.pathSegments.lastOrNull ?? 'download');
    if (name.isEmpty) name = 'download';
    var path = '${dir.path}/$name';
    var i = 1;
    while (await File(path).exists()) { path = '${dir.path}/${name}_(${i++})'; }

    final item = DownloadItem(fileName: path.split('/').last, url: url, path: path);
    state = [item, ...state];
    await _repo.save(item);
    await _run(item, resumeFrom: 0, userAgent: userAgent, cookies: cookies);
  }

  Future<int?> _androidSdk() async {
    try {
      final v = await Process.run('getprop', ['ro.build.version.sdk']);
      return int.tryParse((v.stdout as String).trim());
    } catch (_) { return null; }
  }

  Future<void> _run(DownloadItem item, {required int resumeFrom, String? userAgent, String? cookies}) async {
    final token = CancelToken();
    _tokens[item.id] = token;
    final headers = <String, dynamic>{};
    if (resumeFrom > 0) headers['Range'] = 'bytes=$resumeFrom-';
    if (userAgent != null) headers['User-Agent'] = userAgent;
    if (cookies != null) headers['Cookie'] = cookies;
    try {
      await _dio.download(
        item.url, item.path,
        cancelToken: token,
        deleteOnError: false,
        fileAccessMode: resumeFrom > 0 ? FileAccessMode.append : FileAccessMode.write,
        options: Options(headers: headers, responseType: ResponseType.bytes),
        onReceiveProgress: (received, total) {
          final realTotal = total > 0 ? resumeFrom + total : -1;
          _update(item.id, received: resumeFrom + received, total: realTotal, status: DownloadStatus.downloading);
        },
      );
      _update(item.id, status: DownloadStatus.completed);
    } on DioException catch (e) {
      if (e.type == DioExceptionType.cancel) {
        final cur = state.firstWhere((d) => d.id == item.id, orElse: () => item);
        if (cur.status == DownloadStatus.downloading) _update(item.id, status: DownloadStatus.paused);
      } else {
        _update(item.id, status: DownloadStatus.failed);
      }
    } catch (_) {
      _update(item.id, status: DownloadStatus.failed);
    } finally {
      _tokens.remove(item.id);
    }
  }

  void _update(String id, {int? received, int? total, DownloadStatus? status}) {
    state = [
      for (final d in state)
        if (d.id == id) d.copyWith(received: received, total: total, status: status) else d
    ];
    final cur = state.firstWhere((d) => d.id == id);
    _repo.save(cur);
  }

  void pause(String id) => _tokens[id]?.cancel('paused');

  Future<void> resume(String id) async {
    final item = state.firstWhere((d) => d.id == id);
    final f = File(item.path);
    final len = await f.exists() ? await f.length() : 0;
    _update(id, status: DownloadStatus.downloading);
    await _run(item.copyWith(status: DownloadStatus.downloading), resumeFrom: len);
  }

  Future<void> cancel(String id) async {
    _tokens[id]?.cancel('cancelled');
    _update(id, status: DownloadStatus.cancelled);
  }

  Future<void> remove(String id, {bool deleteFile = false}) async {
    final item = state.firstWhere((d) => d.id == id);
    if (deleteFile) { final f = File(item.path); if (await f.exists()) await f.delete(); }
    state = state.where((d) => d.id != id).toList();
    await _repo.delete(id);
  }
}

final downloadServiceProvider =
    StateNotifierProvider<DownloadService, List<DownloadItem>>((_) => DownloadService(DownloadRepository()));

extension _LastOrNull<E> on List<E> {
  E? get lastOrNull => isEmpty ? null : last;
}
