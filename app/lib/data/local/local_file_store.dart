export 'local_file_store_stub.dart'
    if (dart.library.html) 'local_file_store_web.dart'
    if (dart.library.io) 'local_file_store_native.dart';
