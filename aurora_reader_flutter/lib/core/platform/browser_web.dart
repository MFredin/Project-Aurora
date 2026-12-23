// ignore: avoid_web_libraries_in_flutter
import 'dart:html' as html;
import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

const _flag = 'ravnory_displaced';

bool get displacedByAnotherTab => html.window.sessionStorage[_flag] == '1';

/// Makes this the only tab that writes to the library, using a Web Lock.
/// [onDisplaced] runs when another tab takes over.
Future<void> claimTab(Future<void> Function() onDisplaced) async {
  final navigator = globalContext['navigator'] as JSObject;
  final locks = navigator['locks'] as JSObject?;
  if (locks == null) return;
  final acquired = Completer<void>();
  final held = Completer<JSAny?>(); // never completes
  final callback = ((JSAny? _) {
    acquired.complete();
    return held.future.toJS;
  }).toJS;
  locks
      .callMethod<JSPromise>(
          'request'.toJS, 'ravnory'.toJS, {'steal': true}.jsify(), callback)
      .toDart
      .then((_) {}, onError: (Object _) async {
    html.window.sessionStorage[_flag] = '1';
    await onDisplaced();
    reloadPage();
  });
  await acquired.future;
}

void useThisTab() {
  html.window.sessionStorage.remove(_flag);
  reloadPage();
}

void reloadPage() => html.window.location.reload();

/// Asks the browser not to clear the library when space is short.
void requestPersistentStorage() {
  final navigator = globalContext['navigator'] as JSObject;
  (navigator['storage'] as JSObject?)?.callMethod<JSPromise>('persist'.toJS);
}
