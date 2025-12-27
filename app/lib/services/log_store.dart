import 'package:flutter/foundation.dart';

class LogStore {
  LogStore._();

  static final ValueNotifier<String> value = ValueNotifier<String>('');

  static void clear() => value.value = '';

  static void prepend(String entry) {
    value.value = '$entry\n${value.value}';
  }
}
