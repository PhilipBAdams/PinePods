import 'dart:async';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:pinepods_mobile/entities/downloadable.dart';
import 'package:pinepods_mobile/entities/episode.dart';
import 'package:pinepods_mobile/repository/repository.dart';
import 'package:pinepods_mobile/services/audio/audio_player_service.dart';
import 'package:pinepods_mobile/services/audio/native_audio_player_service.dart';
import 'package:pinepods_mobile/services/settings/settings_service.dart';
import '../../support/factories.dart';
import '../../support/fakes.dart';
import '../../support/in_memory_repository.dart';

class MockRepository extends Mock implements Repository {}

class MockSettings extends Mock implements SettingsService {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(registerCommonFallbacks);

  for (final resume in [false, true]) {
    testWidgets('resume=$resume starts at the episode position only when resuming', (
      tester,
    ) async {
      final repository = MockRepository();
      final settings = MockSettings();
      final episode = buildEpisode(guid: 'pinepods_101', position: 120000);
      when(() => repository.loadQueue()).thenAnswer((_) async => []);
      when(
        () => repository.saveEpisode(episode),
      ).thenAnswer((_) async => episode);
      when(
        () => settings.settingsListener,
      ).thenAnswer((_) => const Stream.empty());
      when(() => settings.playbackSpeed).thenReturn(1.75);
      when(() => settings.trimSilence).thenReturn(false);
      when(() => settings.volumeBoost).thenReturn(false);
      when(() => settings.fastForwardInterval).thenReturn(30);
      when(() => settings.rewindInterval).thenReturn(10);
      when(() => settings.pauseForInterruptions).thenReturn(resume);
      final calls = <MethodCall>[];
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(NativeAudioPlayerService.platform, (
        call,
      ) async {
        calls.add(call);
        if (call.method == 'getPosition') return 0;
        return null;
      });
      const events = MethodChannel('com.pinepods/audio_events');
      messenger.setMockMethodCallHandler(events, (_) async => null);
      addTearDown(() {
        messenger.setMockMethodCallHandler(
          NativeAudioPlayerService.platform,
          null,
        );
        messenger.setMockMethodCallHandler(events, null);
      });
      final service = NativeAudioPlayerService(
        repository: repository,
        settingsService: settings,
      );
      await tester.pump(const Duration(milliseconds: 1));
      await service.playEpisode(episode: episode, resume: resume);
      final play = calls.singleWhere((c) => c.method == 'playEpisode');
      final expected = resume ? 120000 : 0;
      expect(play.arguments['startPosition'], expected);
      expect(episode.position, expected);
      expect(play.arguments['pauseForInterruptions'], resume);
      await service.stop();
      await tester.pump(const Duration(milliseconds: 1));
    });
  }

  testWidgets('stop keeps the position from before native clears the item', (tester) async {
    final repository = MockRepository();
    final settings = MockSettings();
    final episode = buildEpisode(guid: 'pinepods_101', position: 120000);
    when(() => repository.loadQueue()).thenAnswer((_) async => []);
    when(() => repository.saveEpisode(episode)).thenAnswer((_) async => episode);
    when(() => settings.settingsListener).thenAnswer((_) => const Stream.empty());
    when(() => settings.playbackSpeed).thenReturn(1.0);
    when(() => settings.trimSilence).thenReturn(false);
    when(() => settings.volumeBoost).thenReturn(false);
    when(() => settings.fastForwardInterval).thenReturn(30);
    when(() => settings.rewindInterval).thenReturn(10);
    when(() => settings.pauseForInterruptions).thenReturn(true);
    var stopped = false;
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(NativeAudioPlayerService.platform, (call) async {
      if (call.method == 'stop') stopped = true;
      if (call.method == 'getPosition') return stopped ? 0 : 90000;
      return null;
    });
    const events = MethodChannel('com.pinepods/audio_events');
    messenger.setMockMethodCallHandler(events, (_) async => null);
    addTearDown(() {
      messenger.setMockMethodCallHandler(NativeAudioPlayerService.platform, null);
      messenger.setMockMethodCallHandler(events, null);
    });
    final service = NativeAudioPlayerService(repository: repository, settingsService: settings);
    await tester.pump(const Duration(milliseconds: 1));

    await service.playEpisode(episode: episode);
    await service.stop();

    expect(episode.position, 90000);
    expect(service.playPosition.value.position, const Duration(milliseconds: 90000));
    await tester.pump(const Duration(milliseconds: 1));
  });

  test(
    'playing a local download wrapper updates the pinepods_<id> row without leaving a URL duplicate',
    () async {
      final tmpDir = Directory.systemTemp.createTempSync('pinepods_dl_test_');
      addTearDown(() => tmpDir.deleteSync(recursive: true));
      File('${tmpDir.path}/ep101.mp3').writeAsBytesSync(const [1, 2, 3, 4]);

      final repository = newInMemoryRepository();
      final downloadRow = await repository.saveEpisode(
        buildEpisode(
          guid: 'pinepods_101',
          downloadState: DownloadState.downloaded,
          downloadPercentage: 100,
          filepath: tmpDir.path,
          filename: 'ep101.mp3',
          position: 0,
        ),
      );

      final settings = MockSettings();
      when(() => settings.settingsListener).thenAnswer((_) => const Stream.empty());
      when(() => settings.playbackSpeed).thenReturn(1.0);
      when(() => settings.trimSilence).thenReturn(false);
      when(() => settings.volumeBoost).thenReturn(false);
      when(() => settings.fastForwardInterval).thenReturn(30);
      when(() => settings.rewindInterval).thenReturn(10);
      when(() => settings.pauseForInterruptions).thenReturn(true);

      final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(NativeAudioPlayerService.platform, (call) async {
        if (call.method == 'getPosition') return 185000;
        return null;
      });
      const events = MethodChannel('com.pinepods/audio_events');
      messenger.setMockMethodCallHandler(events, (_) async => null);
      addTearDown(() {
        messenger.setMockMethodCallHandler(NativeAudioPlayerService.platform, null);
        messenger.setMockMethodCallHandler(events, null);
      });

      final service = NativeAudioPlayerService(repository: repository, settingsService: settings);
      await pumpEventQueue();

      // Transient wrapper built by PinepodsAudioService: guid is the feed URL.
      final playbackWrapper = buildEpisode(
        guid: 'https://example.com/ep101.mp3',
        downloadState: DownloadState.downloaded,
        filepath: downloadRow.filepath,
        filename: downloadRow.filename,
        position: 0,
      );

      await service.playEpisode(episode: playbackWrapper, resume: true);
      await service.pause();
      await pumpEventQueue();

      final updated = await repository.findEpisodeByGuid('pinepods_101');
      expect(updated?.position, 185000);
      expect(await repository.findEpisodeByGuid('https://example.com/ep101.mp3'), isNull);
    },
  );

  testWidgets('cold start restores last playing episode in paused state and reloads on play()', (
    tester,
  ) async {
    String? savedSnapshot;
    final repository = MockRepository();
    final settings = MockSettings();
    final episode = buildEpisode(guid: 'pinepods_101', title: 'Saved Ep', position: 0, duration: 600000);
    when(() => repository.loadQueue()).thenAnswer((_) async => []);
    when(() => repository.saveEpisode(any())).thenAnswer(
      (inv) async => inv.positionalArguments.first as Episode,
    );
    when(() => settings.settingsListener).thenAnswer((_) => const Stream.empty());
    when(() => settings.playbackSpeed).thenReturn(1.0);
    when(() => settings.trimSilence).thenReturn(false);
    when(() => settings.volumeBoost).thenReturn(false);
    when(() => settings.fastForwardInterval).thenReturn(30);
    when(() => settings.rewindInterval).thenReturn(10);
    when(() => settings.pauseForInterruptions).thenReturn(true);
    when(() => settings.lastPlayingEpisodeJson).thenAnswer((_) => savedSnapshot);
    when(() => settings.lastPlayingEpisodeJson = any()).thenAnswer((inv) {
      savedSnapshot = inv.positionalArguments.single as String?;
      return null;
    });

    final calls = <MethodCall>[];
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(NativeAudioPlayerService.platform, (call) async {
      calls.add(call);
      if (call.method == 'getPosition') return 180000;
      return null;
    });
    const events = MethodChannel('com.pinepods/audio_events');
    messenger.setMockMethodCallHandler(events, (_) async => null);
    addTearDown(() {
      messenger.setMockMethodCallHandler(NativeAudioPlayerService.platform, null);
      messenger.setMockMethodCallHandler(events, null);
    });

    final firstSession = NativeAudioPlayerService(repository: repository, settingsService: settings);
    await tester.pump(const Duration(milliseconds: 1));
    await firstSession.playEpisode(episode: episode, resume: false);
    await firstSession.pause();
    await tester.pump(const Duration(milliseconds: 1));

    // Simulate cold start with a fresh NativeAudioPlayerService instance.
    calls.clear();
    final restarted = NativeAudioPlayerService(repository: repository, settingsService: settings);
    await tester.pump(const Duration(milliseconds: 10));

    expect(restarted.nowPlaying?.title, 'Saved Ep');
    expect(restarted.playingState.value, AudioState.pausing);
    expect(restarted.playPosition.value.position, const Duration(milliseconds: 180000));

    // Tapping play reloads the restored episode at its saved position.
    await restarted.play();
    final playCall = calls.singleWhere((c) => c.method == 'playEpisode');
    expect(playCall.arguments['startPosition'], 180000);

    // Explicit stop clears the persisted snapshot.
    await restarted.stop();
    await tester.pump(const Duration(milliseconds: 10));
    final afterStop = NativeAudioPlayerService(repository: repository, settingsService: settings);
    await tester.pump(const Duration(milliseconds: 10));
    expect(afterStop.nowPlaying, isNull);
  });
}
