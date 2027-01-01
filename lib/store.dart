// Picks the browser version on the web, and a memory-only one in tests.
export 'store_memory.dart' if (dart.library.js_interop) 'store_web.dart';
