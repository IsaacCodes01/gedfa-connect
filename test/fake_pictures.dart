import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

/// The internet for `Image.network`, on paper: a photo arrives when the
/// test says so with [send], or can't come with [fail].
class FakePictures extends Fake implements HttpClient {
  FakePictures._();

  /// Call it inside a test; [stop] before the test ends.
  static FakePictures start() {
    final it = FakePictures._();
    PaintingBinding.instance.imageCache
      ..clear()
      ..clearLiveImages();
    debugNetworkImageHttpClientProvider = () => it;
    return it;
  }

  void stop() {
    debugNetworkImageHttpClientProvider = null;
    PaintingBinding.instance.imageCache
      ..clear()
      ..clearLiveImages();
  }

  /// Every link asked for, in order.
  final asked = <String>[];
  final _open = <String, Completer<Uint8List?>>{};

  @override
  bool autoUncompress = true;

  @override
  Future<HttpClientRequest> getUrl(Uri url) async {
    asked.add('$url');
    return _Request(
      (_open['$url'] ??= Completer()).future.whenComplete(
        // The next try asks again
        () => _open.remove('$url'),
      ),
    );
  }

  void send(String url, Uint8List png) => _open[url]!.complete(png);
  void fail(String url) => _open[url]!.complete(null);
}

class _Request extends Fake implements HttpClientRequest {
  _Request(this.answer);

  final Future<Uint8List?> answer;

  @override
  final HttpHeaders headers = _Headers();

  @override
  Future<HttpClientResponse> close() async => _Response(await answer);
}

class _Headers extends Fake implements HttpHeaders {
  @override
  void add(String name, Object value, {bool preserveHeaderCase = false}) {}
}

class _Response extends Fake implements HttpClientResponse {
  _Response(this.png);

  final Uint8List? png;

  @override
  int get statusCode => png == null ? 404 : 200;
  @override
  int get contentLength => png?.length ?? 0;
  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int>)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) => Stream<List<int>>.value(png ?? Uint8List(0)).listen(
    onData,
    onError: onError,
    onDone: onDone,
    cancelOnError: cancelOnError,
  );

  @override
  Future<E> drain<E>([E? futureValue]) async => futureValue as E;
}

/// A small PNG of one colour.
Future<Uint8List> onePng(WidgetTester tester, ui.Color colour) async =>
    (await tester.runAsync(() async {
      final recorder = ui.PictureRecorder();
      ui.Canvas(recorder).drawColor(colour, ui.BlendMode.src);
      final image = await recorder.endRecording().toImage(30, 40);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data!.buffer.asUint8List();
    }))!;

/// Time for a picture to be read, without the clock of the test moving.
Future<void> settleImages(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
  }
}
