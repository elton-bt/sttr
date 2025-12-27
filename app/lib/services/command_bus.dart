import 'dart:async';
import 'package:flutter/foundation.dart';

typedef CommandSender = Future<void> Function(String);
typedef BoolSupplier = bool Function();

enum ConnectionStatus { disconnected, connecting, connected }

class CommandBus {
  CommandBus._();

  static final CommandBus instance = CommandBus._();

  CommandSender? _sender;
  BoolSupplier? _isConnected;

  final ValueNotifier<ConnectionStatus> connectionStatus = ValueNotifier(
    ConnectionStatus.disconnected,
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

  Future<bool> send(String cmd) async {
    if (_sender == null || !isConnected) return false;
    await _sender!(cmd);
    return true;
  }

  Future<bool> sendMany(
    Iterable<String> cmds, {
    Duration gap = const Duration(milliseconds: 30),
  }) async {
    if (_sender == null || !isConnected) return false;
    for (final cmd in cmds) {
      await _sender!(cmd);
      if (gap > Duration.zero) {
        await Future.delayed(gap);
      }
    }
    return true;
  }
}
