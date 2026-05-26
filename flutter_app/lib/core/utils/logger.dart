import 'dart:developer' as dev;

void logI(String tag, Object? msg) => dev.log('$msg', name: tag);
void logE(String tag, Object? msg, [Object? err, StackTrace? st]) =>
    dev.log('$msg', name: tag, error: err, stackTrace: st);
