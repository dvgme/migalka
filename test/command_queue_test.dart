import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:migalka/core/command_queue.dart';

void main() {
  test(
    'keeps explicit actions in order and sends the latest snapshot',
    () async {
      final gate = Completer<void>();
      final sent = <String>[];
      final queue = CommandQueue((error) => fail('$error'));

      queue.add(() => gate.future, replaceable: false);
      void add(String command, {required bool replaceable}) {
        queue.add(() async => sent.add(command), replaceable: replaceable);
      }

      add('brightness 20', replaceable: true);
      add('power off', replaceable: false);
      add('power on', replaceable: false);
      add('brightness 40', replaceable: true);
      add('brightness 80', replaceable: true);
      gate.complete();
      await queue.idle;

      expect(sent, ['power off', 'power on', 'brightness 80']);
    },
  );

  test('retries a rejected write twice and reports other failures', () async {
    final errors = <Object>[];
    final queue = CommandQueue(errors.add)..hz = 1000;
    final busy = StateError('busy');
    final failure = StateError('failed');
    var attempts = 0;

    queue.add(() async {
      final written = await queue.write(
        () async {
          if (++attempts < 3) throw busy;
        },
        valid: () => true,
        retryOn: (error) => identical(error, busy),
      );
      expect(written, isTrue);
      await queue.write(
        () async => throw failure,
        valid: () => true,
        retryOn: (error) => identical(error, busy),
      );
    }, replaceable: false);
    await queue.idle;

    expect(attempts, 3);
    expect(errors, [failure]);
  });

  test('stops retrying after the connection is invalidated', () async {
    final queue = CommandQueue((error) => fail('$error'));
    var valid = true, attempts = 0;

    final written = await queue.write(
      () async {
        attempts++;
        valid = false;
        throw StateError('disconnected');
      },
      valid: () => valid,
      retryOn: (_) => true,
    );

    expect(written, isFalse);
    expect(attempts, 1);
  });

  test('paces two packets inside the same render', () async {
    final queue = CommandQueue((error) => fail('$error'))..hz = 50;
    final clock = Stopwatch()..start();
    final times = <Duration>[];

    queue.add(() async {
      for (var i = 0; i < 2; i++) {
        await queue.write(
          () async => times.add(clock.elapsed),
          valid: () => true,
          retryOn: (_) => false,
        );
      }
    }, replaceable: false);
    await queue.idle;

    expect(times.length, 2);
    expect((times[1] - times[0]).inMilliseconds, greaterThanOrEqualTo(19));
  });
}
