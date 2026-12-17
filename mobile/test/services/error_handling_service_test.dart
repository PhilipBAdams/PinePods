import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pinepods_mobile/services/error_handling_service.dart';

void main() {
  test('recognizes Dart TimeoutException and formatted timeout strings as server connection errors', () {
    final timeout = TimeoutException('Future not completed', const Duration(seconds: 15));
    expect(ErrorHandlingService.isServerConnectionError(timeout), isTrue);
    expect(
      'Failed to load server downloads: $timeout'.isServerConnectionError,
      isTrue,
    );
    expect('offline'.isServerConnectionError, isTrue);
    expect(
      ErrorHandlingService.isServerConnectionError(const SocketException('No route to host')),
      isTrue,
    );
    expect('Invalid JSON payload'.isServerConnectionError, isFalse);
  });
}
