import 'dart:async';
import 'package:flutter/foundation.dart';

typedef CommandSender = Future<void> Function(String);
typedef BoolSupplier = bool Function();

class CommandBus {
  CommandBus._();

  static final CommandBus instance = CommandBus._();

  CommandSender? _sender;
  BoolSupplier? _isConnected;

  VoidCallback register({required CommandSender sender, required BoolSupplier isConnected}) {
    _sender = sender;
    _isConnected = isConnected;
    return () {
      if (_sender == sender) _sender = null;
      if (_isConnected == isConnected) _isConnected = null;
    };
  }

  bool get isConnected => _isConnected?.call() ?? false;

  Future<bool> send(String cmd) async {
    if (_sender == null || !isConnected) return false;
    await _sender!(cmd);
    return true;
  }

  Future<bool> sendMany(Iterable<String> cmds, {Duration gap = const Duration(milliseconds: 30)}) async {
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
