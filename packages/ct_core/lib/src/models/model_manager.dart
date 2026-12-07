import 'dart:async';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

import '../cancel.dart';
import '../diagnostics/event_log.dart';
import '../diagnostics/log_event.dart';
import 'model_catalog.dart';

enum ModelStatus {
  /// All files present and verified.
  installed,

  /// At least one file is missing.
  missing,

  /// A file exists but its size or checksum is wrong.
  corrupt,
}

/// Thrown when a model is needed but not downloaded and downloading was not
/// allowed. The message tells the user how to get it.
class ModelNotInstalledException implements Exception {
  ModelNotInstalledException(this.spec);

  final ModelSpec spec;

  @override
  String toString() =>
      'Model "${spec.displayName}" is not downloaded '
      '(${formatBytes(spec.totalSize)} from ${spec.hosts.join(', ')}). '
      'Download it in Settings or run: cts models download ${spec.id}';
}

class ModelDownloadException implements Exception {
  ModelDownloadException(this.message, {this.network = false, this.checksum = false});

  final String message;

  /// The file came but is not the right one: another address may give it.
  final bool checksum;

  /// The connection failed or broke: worth trying again (the download
  /// resumes where it stopped).
  final bool network;

  @override
  String toString() => 'ModelDownloadException: $message';
}

/// Progress of a model download in bytes across all its files.
class DownloadProgress {
  const DownloadProgress(this.received, this.total, this.file);

  final int received;
  final int total;
  final String file;

  double get fraction => total <= 0 ? 0 : received / total;
}

/// Downloads, verifies and locates models under `models/<model id>/`.
///
/// Downloads never start implicitly: callers pass `allowDownload: true` only
/// after the user agreed (GUI dialog) or asked for it (`cts models download`).
/// The id an imported model of one's own is reported under.
const customModelId = 'custom';

class ModelManager {
  ModelManager(
    this.root, {
    EventLog? log,
    HttpClient Function()? httpClientFactory,
    this.downloadAttempts = 4,
    this.retryDelay = const Duration(seconds: 3),
  }) : _log = log ?? EventLog.silent(),
       _httpClientFactory = httpClientFactory ?? _defaultClient;

  /// Tries per file when the connection fails or breaks (the next try
  /// resumes the partial file), waiting [retryDelay] × the try number.
  final int downloadAttempts;
  final Duration retryDelay;

  final Directory root;
  final EventLog _log;
  final HttpClient Function() _httpClientFactory;

  static const userAgent = 'ComicTranslateScreen-ModelManager';

  static HttpClient _defaultClient() => HttpClient()
    ..findProxy = HttpClient.findProxyFromEnvironment
    ..connectionTimeout = const Duration(seconds: 30)
    ..userAgent = userAgent;

  Directory dirOf(ModelSpec spec) => Directory(p.join(root.path, spec.id));

  File fileOf(ModelSpec spec, String name) => File(p.join(dirOf(spec).path, name));

  /// Path of [name] in [spec], downloading first if [allowDownload].
  Future<String> ensureFile(
    ModelSpec spec,
    String name, {
    bool allowDownload = false,
    void Function(DownloadProgress)? onProgress,
    CancelToken? cancel,
  }) async {
    await ensure(spec, allowDownload: allowDownload, onProgress: onProgress, cancel: cancel);
    return fileOf(spec, name).path;
  }

  Future<void> ensure(
    ModelSpec spec, {
    bool allowDownload = false,
    void Function(DownloadProgress)? onProgress,
    CancelToken? cancel,
  }) async {
    if (await status(spec) == ModelStatus.installed) return;
    if (!allowDownload) throw ModelNotInstalledException(spec);
    await download(spec, onProgress: onProgress, cancel: cancel);
  }

  /// Quick status: existence, size and a cached checksum marker. Use
  /// [verify] for a full re-hash. Why a model is not installed goes to the
  /// log (once per model, file, reason and place): which file, where it was
  /// looked for, and what was wrong.
  Future<ModelStatus> status(ModelSpec spec) async {
    var anyMissing = false;
    for (final f in spec.files) {
      final problem = await fileProblem(spec, f);
      if (problem == null) continue;
      _noteProblem(spec, f, problem);
      if (problem.kind != ModelFileProblemKind.missing) return ModelStatus.corrupt;
      anyMissing = true;
    }
    return anyMissing ? ModelStatus.missing : ModelStatus.installed;
  }

  /// What is wrong with file [f] of [spec], or null when it is in place
  /// (size and checksum right; the checksum is cached in a marker file).
  Future<ModelFileProblem?> fileProblem(ModelSpec spec, ModelFile f) async {
    final file = fileOf(spec, f.name);
    if (!file.existsSync()) {
      final part = File('${file.path}.part');
      return ModelFileProblem(
        ModelFileProblemKind.missing,
        file.path,
        part.existsSync() ? 'partly downloaded: ${part.lengthSync()} of ${f.size} bytes' : null,
      );
    }
    final size = await file.length();
    if (size != f.size) {
      return ModelFileProblem(ModelFileProblemKind.size, file.path, '$size bytes, expected ${f.size}');
    }
    if (!await _markerMatches(file, f)) {
      final actual = await _sha256(file);
      if (actual != f.sha256) {
        return ModelFileProblem(ModelFileProblemKind.checksum, file.path, 'sha256 $actual, expected ${f.sha256}');
      }
      await _writeMarker(file, f);
    }
    return null;
  }

  final _noted = <String>{};

  void _noteProblem(ModelSpec spec, ModelFile f, ModelFileProblem problem) {
    if (!_noted.add('${spec.id}|${f.name}|${problem.kind.name}|${problem.path}')) return;
    _log.info('model_not_installed', {
      'model': spec.id,
      'file': f.name,
      'reason': problem.kind.name,
      'path': problem.path,
      if (problem.detail != null) 'detail': problem.detail,
    });
  }

  /// Re-hashes every file. Returns the files that failed.
  Future<List<String>> verify(ModelSpec spec) async {
    final bad = <String>[];
    for (final f in spec.files) {
      final file = fileOf(spec, f.name);
      if (!file.existsSync() || await _sha256(file) != f.sha256) {
        bad.add(f.name);
      } else {
        await _writeMarker(file, f);
      }
    }
    _log.info('model_verify', {'model': spec.id, 'bad': bad});
    return bad;
  }

  Future<void> delete(ModelSpec spec) async {
    final dir = dirOf(spec);
    if (dir.existsSync()) await dir.delete(recursive: true);
    _log.info('model_delete', {'model': spec.id});
  }

  /// Installs model files from disk, for computers without internet: every
  /// file (also inside folders and zip archives) whose size and SHA-256 match
  /// a file of [catalog] is copied into place. Other files are reported as
  /// not matching.
  Future<List<ModelImportResult>> importFiles(List<String> paths, {List<ModelSpec> catalog = ModelCatalog.all}) async {
    final bySize = <int, List<(ModelSpec, ModelFile)>>{};
    for (final spec in catalog) {
      for (final f in spec.files) {
        (bySize[f.size] ??= []).add((spec, f));
      }
    }
    final results = <ModelImportResult>[];
    final staging = Directory(p.join(root.path, '_import'));

    Future<void> offer(File file, String label) async {
      final candidates = bySize[await file.length()];
      if (candidates == null) {
        // A model of one's own (llama.cpp, GGUF): kept apart, used as the
        // offline translator's "Own model".
        if (label.toLowerCase().endsWith('.gguf') && await _isGguf(file)) {
          final name = p.basename(label);
          final target = File(p.join(customDir.path, name));
          await target.parent.create(recursive: true);
          final part = File('${target.path}.importing');
          await file.copy(part.path);
          if (target.existsSync()) await target.delete();
          await part.rename(target.path);
          _log.info('model_import_custom', {'file': name});
          results.add(ModelImportResult(label, model: customModelId, file: name));
          return;
        }
        results.add(ModelImportResult(label, error: 'not a known model file'));
        return;
      }
      final hash = await _sha256(file);
      for (final (spec, f) in candidates) {
        if (f.sha256 != hash) continue;
        final target = fileOf(spec, f.name);
        await target.parent.create(recursive: true);
        final part = File('${target.path}.importing');
        await file.copy(part.path);
        if (target.existsSync()) await target.delete();
        await part.rename(target.path);
        await _writeMarker(target, f);
        _log.info('model_import', {'model': spec.id, 'file': f.name});
        results.add(ModelImportResult(label, model: spec.id, file: f.name));
        return;
      }
      results.add(ModelImportResult(label, error: 'checksum does not match any known model file'));
    }

    try {
      for (final path in paths) {
        if (FileSystemEntity.isDirectorySync(path)) {
          for (final f in Directory(path).listSync(recursive: true).whereType<File>()) {
            await offer(f, f.path);
          }
        } else if (p.extension(path).toLowerCase() == '.zip') {
          final input = InputFileStream(path);
          try {
            for (final entry in ZipDecoder().decodeStream(input).files) {
              if (!entry.isFile) continue;
              if (!bySize.containsKey(entry.size)) {
                results.add(ModelImportResult('$path/${entry.name}', error: 'not a known model file'));
                continue;
              }
              await staging.create(recursive: true);
              final tmp = File(p.join(staging.path, 'entry'));
              final out = OutputFileStream(tmp.path);
              try {
                entry.writeContent(out);
              } finally {
                await out.close();
              }
              await offer(tmp, '$path/${entry.name}');
              await tmp.delete();
            }
          } finally {
            await input.close();
          }
        } else if (File(path).existsSync()) {
          await offer(File(path), path);
        } else {
          results.add(ModelImportResult(path, error: 'file not found'));
        }
      }
    } finally {
      if (staging.existsSync()) await staging.delete(recursive: true);
    }
    return results;
  }

  /// Where models of one's own (GGUF files of llama.cpp) are kept.
  Directory get customDir => Directory(p.join(root.path, 'custom'));

  /// The models of one's own, by file name.
  List<File> customModels() {
    if (!customDir.existsSync()) return const [];
    return [
      for (final f in customDir.listSync().whereType<File>())
        if (f.path.toLowerCase().endsWith('.gguf')) f,
    ]..sort((a, b) => a.path.compareTo(b.path));
  }

  static Future<bool> _isGguf(File f) async {
    final raf = await f.open();
    try {
      return String.fromCharCodes(await raf.read(4)) == 'GGUF';
    } finally {
      await raf.close();
    }
  }

  /// Downloads missing or broken files, resuming partial downloads.
  Future<void> download(ModelSpec spec, {void Function(DownloadProgress)? onProgress, CancelToken? cancel}) async {
    final token = cancel ?? CancelToken.none;
    await dirOf(spec).create(recursive: true);
    final total = spec.totalSize;
    var doneBefore = 0;
    final log = _log.child(stage: 'model_download');
    log.info('model_download_start', {
      'model': spec.id,
      'bytes': total,
      'hosts': spec.hosts.toList(),
      'folder': dirOf(spec).path,
    });
    final sw = Stopwatch()..start();
    try {
      for (final f in spec.files) {
        token.throwIfCancelled();
        final target = fileOf(spec, f.name);
        // Checked again right before downloading: a file that is in place
        // is never downloaded again.
        final problem = await fileProblem(spec, f);
        if (problem == null) {
          log.info('model_file_present', {'model': spec.id, 'file': f.name});
        } else {
          log.info('model_file_download', {
            'model': spec.id,
            'file': f.name,
            'reason': problem.kind.name,
            'path': problem.path,
            if (problem.detail != null) 'detail': problem.detail,
          });
          // Each address in turn: a refusal (404, 403…) goes to the next at
          // once, a broken connection is tried again first. The partial
          // file carries over (the same bytes at every address).
          final urls = f.urls;
          for (var u = 0; u < urls.length; u++) {
            final url = urls[u];
            final last = u == urls.length - 1;
            if (u > 0) {
              log.warn('model_download_mirror', {'model': spec.id, 'file': f.name, 'host': Uri.parse(url).host});
            }
            var done = false;
            for (var attempt = 1; ; attempt++) {
              try {
                await _downloadFile(f, url, target, token, (received) {
                  onProgress?.call(DownloadProgress(doneBefore + received, total, f.name));
                });
                done = true;
                break;
              } on ModelDownloadException catch (e) {
                if (e.checksum && !last) break;
                if (!e.network || attempt >= downloadAttempts) {
                  if (last) rethrow;
                  log.warn('model_download_address_failed', {
                    'model': spec.id,
                    'file': f.name,
                    'host': Uri.parse(url).host,
                    'error': e.message,
                  });
                  break;
                }
                log.warn('model_download_retry', {
                  'model': spec.id,
                  'file': f.name,
                  'attempt': attempt,
                  'error': e.message,
                });
                await token.wait(retryDelay * attempt);
              }
            }
            if (done) break;
          }
        }
        doneBefore += f.size;
        onProgress?.call(DownloadProgress(doneBefore, total, f.name));
      }
      log.log(LogLevel.info, 'model_download_end', durMs: sw.elapsedMilliseconds, data: {'model': spec.id});
    } catch (e, st) {
      if (e is CancelledException) {
        log.info('model_download_cancelled', {'model': spec.id});
      } else {
        log.error('model_download_failed', e, st, {'model': spec.id});
      }
      rethrow;
    }
  }

  Future<void> _downloadFile(
    ModelFile f,
    String url,
    File target,
    CancelToken cancel,
    void Function(int) onBytes,
  ) async {
    final part = File('${target.path}.part');
    var offset = part.existsSync() ? await part.length() : 0;
    if (offset > f.size) {
      await part.delete();
      offset = 0;
    }

    final client = _httpClientFactory();
    cancel.onCancel(() => client.close(force: true));
    try {
      if (offset < f.size) {
        final request = await client.getUrl(Uri.parse(url));
        if (offset > 0) request.headers.set(HttpHeaders.rangeHeader, 'bytes=$offset-');
        final response = await request.close();
        if (response.statusCode == HttpStatus.ok) {
          offset = 0; // server ignored the range: restart
        } else if (response.statusCode != HttpStatus.partialContent) {
          await response.drain<void>();
          throw ModelDownloadException('GET $url failed with HTTP ${response.statusCode}');
        }
        final sink = part.openWrite(mode: offset == 0 ? FileMode.write : FileMode.append);
        var received = offset;
        try {
          await for (final chunk in response) {
            if (cancel.isCancelled) break;
            sink.add(chunk);
            received += chunk.length;
            onBytes(received);
          }
        } finally {
          await sink.flush();
          await sink.close();
        }
        cancel.throwIfCancelled();
      }
    } on SocketException catch (e) {
      cancel.throwIfCancelled();
      throw ModelDownloadException('Network error while downloading ${f.name}: ${e.message}', network: true);
    } on HttpException catch (e) {
      cancel.throwIfCancelled();
      throw ModelDownloadException('Network error while downloading ${f.name}: ${e.message}', network: true);
    } on TlsException catch (e) {
      cancel.throwIfCancelled();
      throw ModelDownloadException('Secure connection broke while downloading ${f.name}: ${e.message}', network: true);
    } finally {
      client.close(force: true);
    }

    final size = await part.length();
    if (size != f.size) {
      throw ModelDownloadException(
        '${f.name}: expected ${f.size} bytes, got $size (download incomplete, retry to resume)',
        network: true,
      );
    }
    final actual = await _sha256(part);
    if (actual != f.sha256) {
      await part.delete();
      throw ModelDownloadException(
        '${f.name}: checksum mismatch (expected ${f.sha256}, got $actual); file deleted',
        checksum: true,
      );
    }
    if (target.existsSync()) await target.delete();
    await part.rename(target.path);
    await _writeMarker(target, f);
  }

  // A small sidecar file records that the file was hashed at a given size and
  // modification time, so startup does not re-hash hundreds of megabytes.
  File _marker(File file) => File('${file.path}.verified');

  Future<bool> _markerMatches(File file, ModelFile f) async {
    final marker = _marker(file);
    if (!marker.existsSync()) return false;
    final stat = await file.stat();
    return (await marker.readAsString()).trim() == '${f.sha256} ${stat.size} ${stat.modified.millisecondsSinceEpoch}';
  }

  Future<void> _writeMarker(File file, ModelFile f) async {
    final stat = await file.stat();
    await _marker(file).writeAsString('${f.sha256} ${stat.size} ${stat.modified.millisecondsSinceEpoch}');
  }

  static Future<String> _sha256(File file) async => (await sha256.bind(file.openRead()).first).toString();
}

/// Why a model file does not count as installed.
enum ModelFileProblemKind {
  /// No file (perhaps a partial download).
  missing,

  /// The file has another size.
  size,

  /// The file has the right size but other contents.
  checksum,
}

class ModelFileProblem {
  const ModelFileProblem(this.kind, this.path, [this.detail]);

  final ModelFileProblemKind kind;

  /// Where the file was looked for.
  final String path;

  /// Sizes or checksums, a partial download.
  final String? detail;

  @override
  String toString() => '${kind.name} ($path${detail == null ? '' : ': $detail'})';
}

String formatBytes(int bytes) {
  if (bytes < 1024) return '$bytes B';
  const units = ['KB', 'MB', 'GB'];
  var v = bytes / 1024;
  var i = 0;
  while (v >= 1024 && i < units.length - 1) {
    v /= 1024;
    i++;
  }
  return '${v.toStringAsFixed(v >= 100 ? 0 : 1)} ${units[i]}';
}

/// What [ModelManager.importFiles] did with one file.
class ModelImportResult {
  const ModelImportResult(this.path, {this.model, this.file, this.error});

  /// The file given, or `archive.zip/entry` for files inside a zip.
  final String path;

  /// Id and file name of the model file it was installed as.
  final String? model;
  final String? file;

  /// Why it was not installed.
  final String? error;

  bool get imported => model != null;
}
