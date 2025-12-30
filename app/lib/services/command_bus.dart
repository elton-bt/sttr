import 'dart:async';
import 'package:flutter/foundation.dart';

typedef CommandSender = Future<void> Function(String);
typedef BoolSupplier = bool Function();

enum ConnectionStatus { disconnected, connecting, connected }

class RepsProgress {
  const RepsProgress({this.count = 0, this.target = 0, this.done = false});

  final int count;
  final int target;
  final bool done;

  RepsProgress copyWith({int? count, int? target, bool? done}) {
    return RepsProgress(
      count: count ?? this.count,
      target: target ?? this.target,
      done: done ?? this.done,
    );
  }
}

class CommandBus {
  CommandBus._();

  static final CommandBus instance = CommandBus._();

  CommandSender? _sender;
  BoolSupplier? _isConnected;

  final ValueNotifier<ConnectionStatus> connectionStatus = ValueNotifier(
    ConnectionStatus.disconnected,
  );

  final ValueNotifier<RepsProgress> repsProgress = ValueNotifier(
    const RepsProgress(),
  );

  VoidCallback register({
    required CommandSender sender,
    required BoolSupplier isConnected,
  }) {
    _sender = sender;
    _isConnected = isConnected;
    return () {
      if (_sender == sender) _sender = null;
      if (_isConnected == isConnected) _isConnected = null;
    };
  }

  ConnectionStatus get status => connectionStatus.value;

  void setStatus(ConnectionStatus status) {
    if (connectionStatus.value != status) {
      connectionStatus.value = status;
    }
  }

  bool get isConnected =>
      _isConnected?.call() ?? status == ConnectionStatus.connected;

  bool get isConnecting => status == ConnectionStatus.connecting;

  void setRepsTarget(int target) {
    repsProgress.value = RepsProgress(count: 0, target: target, done: false);
  }

  void updateRepsCount(int count) {
    final current = repsProgress.value;

    // Se já finalizou, ignora telemetria atrasada (ou cliques no pushbutton).
    if (current.done) return;

    final capped = (current.target > 0)
        ? count.clamp(0, current.target)
        : count;

    repsProgress.value = RepsProgress(
      count: capped,
      target: current.target,
      done: current.done,
    );
  }

  void markRepsDone() {
    final current = repsProgress.value;
    repsProgress.value = current.copyWith(done: true);
  }

  void resetReps() {
    repsProgress.value = const RepsProgress();
  }

  static const Duration _defaultSendTimeout = Duration(seconds: 2);

  // Serializa envios para evitar interleaving de bytes quando múltiplas telas
  // disparam comandos ao mesmo tempo (ex.: sync '?' da Home durante um start
  // de treino). Sem isso, comandos multi-byte como 'V...;' podem ser corrompidos.
  Future<void> _sendChain = Future<void>.value();

  Future<T> _enqueueSend<T>(Future<T> Function() action) {
    final completer = Completer<T>();

    _sendChain = _sendChain
        .then((_) async {
          try {
            completer.complete(await action());
          } catch (e, st) {
            completer.completeError(e, st);
          }
        })
        .catchError((_) {
          // Garante que uma falha não quebre a cadeia.
        });

    return completer.future;
  }

  Future<bool> send(
    String cmd, {
    Duration timeout = _defaultSendTimeout,
  }) async {
    return _enqueueSend(() async {
      if (_sender == null || !isConnected) return false;
      try {
        await _sender!(cmd).timeout(timeout);
        return true;
      } catch (_) {
        return false;
      }
    });
  }

  Future<bool> sendMany(
    Iterable<String> cmds, {
    Duration gap = const Duration(milliseconds: 30),
    Duration timeoutPerCommand = _defaultSendTimeout,
  }) async {
    return _enqueueSend(() async {
      if (_sender == null || !isConnected) return false;
      for (final cmd in cmds) {
        try {
          await _sender!(cmd).timeout(timeoutPerCommand);
        } catch (_) {
          return false;
        }
        if (gap > Duration.zero) {
          await Future.delayed(gap);
        }
      }
      return true;
    });
  }
}
