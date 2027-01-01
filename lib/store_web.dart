import 'dart:js_interop';

// These call the functions in web/tracker.js.
@JS('trackerStore.load')
external String? _load();

@JS('trackerStore.save')
external void _save(String json);

@JS('trackerStore.getPhoto')
external JSPromise<JSString?> _getPhoto(String key);

@JS('trackerStore.pickPhoto')
external JSPromise<JSString?> _pickPhoto(String key);

@JS('trackerStore.flipPhoto')
external JSPromise<JSString> _flipPhoto(String key);

String? loadState() => _load();

void saveState(String json) => _save(json);

Future<String?> getPhoto(String key) async =>
    (await _getPhoto(key).toDart)?.toDart;

Future<String?> pickPhoto(String key) async =>
    (await _pickPhoto(key).toDart)?.toDart;

Future<String?> flipPhoto(String key) async =>
    (await _flipPhoto(key).toDart).toDart;
