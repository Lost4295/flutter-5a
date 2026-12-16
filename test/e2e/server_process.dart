import 'dart:async';
import 'dart:convert';
import 'dart:io';

final _listeningPattern = RegExp(r'listening on port (\d+)');

final serverDirectory = Directory('server');

const e2eReconnectGrace = Duration(seconds: 1);

String? missingServerReason() {
    if (!File('${serverDirectory.path}/package.json').existsSync()) {
        return 'server/ not found: run the tests from the project root';
    }
    if (!Directory('${serverDirectory.path}/node_modules/tsx').existsSync()) {
        return 'server dependencies missing: run "npm install" in server/';
    }
    return null;
}

final class ServerProcess {
    ServerProcess._(this._process, this.port, this.logs);

    final Process _process;
    final int port;
    final List<String> logs;

    Uri get url => Uri.parse('ws://127.0.0.1:$port');

    static Future<ServerProcess> start({int port = 0, Duration reconnectGrace = e2eReconnectGrace}) async {
        final process = await Process.start(
            'node',
            ['--import', 'tsx', 'src/index.ts'],
            workingDirectory: serverDirectory.path,
            environment: {'PORT': '$port', 'RECONNECT_GRACE_MS': '${reconnectGrace.inMilliseconds}'},
            runInShell: false,
        );

        final logs = <String>[];
        final listening = Completer<int>();
        void onLine(String line) {
            logs.add(line);
            final match = _listeningPattern.firstMatch(line);
            if (match != null && !listening.isCompleted) {
                listening.complete(int.parse(match.group(1)!));
            }
        }

        process.stdout.transform(utf8.decoder).transform(const LineSplitter()).listen(onLine);
        process.stderr.transform(utf8.decoder).transform(const LineSplitter()).listen(onLine);
        unawaited(
            process.exitCode.then((code) {
                if (!listening.isCompleted) {
                    listening.completeError(StateError('server exited with code $code:\n${logs.join('\n')}'));
                }
            }),
        );

        final actualPort = await listening.future.timeout(const Duration(seconds: 30));
        return ServerProcess._(process, actualPort, logs);
    }

    Future<void> stop() async {
        _process.kill();
        await _process.exitCode.timeout(const Duration(seconds: 10), onTimeout: () => -1);
    }
}
