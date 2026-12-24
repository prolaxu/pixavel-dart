import 'package:flutter/material.dart';

import '../app/host.dart';
import '../app/plugin.dart';
import '../app/session.dart';
import '../ui/form_scope.dart';
import '../ui/node_view.dart';
import 'actions.dart';
import 'definition.dart';
import 'expr.dart';
import 'form.dart';
import 'state.dart';

/// The steps this package knows, one for each name under `actions` in
/// spec/page.schema.json.
final Map<String, UiActionHandler> builtInActions = {
  'request': _request,
  'navigate': (call) =>
      call.host.navigate(call.context, call.text('to'), call.map('params'), replace: call.flag('replace')),
  'back': _back,
  'set': _set,
  'append': (call) => _edit(call, (path) => call.page.append(path, call.value('value'))),
  'remove': (call) => _edit(call, (path) => call.page.removeAt(path, _index(call))),
  'move': (call) => _edit(call, (path) => call.page.move(path, _index(call), int.tryParse(call.text('by')) ?? 0)),
  'toast': (call) => call.host.toast(call.context, call.text('message'), call.string('tone')),
  'refresh': (call) => call.page.refresh(id: call.string('list')),
  'confirm': _confirm,
  'sheet': (call) => _popup(call, _openSheet),
  'dialog': (call) => _popup(call, _openDialog),
  'sign_in': _signIn,
  'sign_out': _signOut,
  'native': (call) => call.host.native(call.context, call.text('name'), call.map('args')),
};

/// A part of a response: `data` or `data.items`.
Object? readFrom(Object? result, String from) => readPath(result, from.split('.'));

Future<Object?> _request(UiCall call) async {
  final url = call.action.args['url'];
  final response = await call.host.send(
    call.string('method') ?? 'GET',
    url == null ? '' : asUrl(url, call.scope),
    query: call.map('query'),
    body: call.value('body'),
  );
  if (!response.ok) throw UiFailed(response);
  return response.body;
}

PixavelSession _session(UiCall call) =>
    call.host.session ?? (throw StateError('Signing in needs a session: give one to your PixavelHost.'));

Future<void> _signIn(UiCall call) async {
  final token = call.text('token');
  if (token.isEmpty) throw StateError('The server gave no token to sign in with.');
  final refresh = call.text('refresh'), refreshUrl = call.text('refresh_url');
  await _session(call).signIn(
    token,
    user: call.text('user'),
    shared: call.map('shared'),
    refresh: refresh.isEmpty ? null : refresh,
    refreshUrl: refreshUrl.isEmpty ? null : refreshUrl,
  );
  // This page belongs to somebody who is not there any more.
  throw const UiStop();
}

Future<void> _signOut(UiCall call) async {
  await _session(call).signOut();
  throw const UiStop();
}

void _set(UiCall call) {
  final path = call.text('path');
  call.write(path, call.value('value'));
  call.page.forgetMistake(path);
}

void _edit(UiCall call, void Function(String path) change) {
  final path = call.text('path');
  change(path);
  call.page.forms.last.touch(path);
}

int _index(UiCall call) => int.tryParse(call.text('index')) ?? -1;

Future<void> _back(UiCall call) async {
  final result = call.value('result'), form = call.page.forms.last;
  final mayGo = await mayLeave(call.context, form, call.host);
  if (!mayGo || !call.isOpen) throw const UiStop();
  // The page's own context, and the page is open.
  // ignore: use_build_context_synchronously
  call.host.back(call.context, result);
}

Future<void> _confirm(UiCall call) async {
  final yes = await ask(
    call.context,
    call.host,
    title: call.text('title'),
    message: call.string('message'),
    yes: call.string('yes'),
    no: call.string('no'),
    danger: call.flag('danger'),
  );
  if (!yes) throw const UiStop();
}

typedef _Open = Future<Object?> Function(UiCall call, UiNode node, UiForm form, Widget content);

/// Opens something over the page that shares its state. Its fields are checked on their
/// own, and what the server says about them goes when it closes.
Future<Object?> _popup(UiCall call, _Open open) async {
  final node = call.action.node, page = call.page;
  if (node == null) return null;
  final form = UiForm(confirmLeave: call.flag('confirmLeave')), mistakes = page.mistakes;
  page.forms.add(form);
  if (mistakes.isNotEmpty) page.write('state.errors', const <String, dynamic>{});
  try {
    return await open(call, node, form, FormScope(form: form, host: call.host, child: NodeView(node, call.scope)));
  } finally {
    page.forms.remove(form);
    if (page.isOpen && !identical(page.mistakes, mistakes)) page.write('state.errors', mistakes);
  }
}

Future<Object?> _openSheet(UiCall call, UiNode node, UiForm form, Widget content) => showModalBottomSheet<Object?>(
  context: call.context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  // Dragging closes it without asking.
  enableDrag: !form.confirmLeave,
  builder: (context) {
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    // A list scrolls by itself and needs a height; anything else is as high as it is.
    return node.fills
        ? Padding(
            padding: EdgeInsets.only(bottom: keyboard),
            child: FractionallySizedBox(heightFactor: 0.85, child: content),
          )
        : SingleChildScrollView(padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + keyboard), child: content);
  },
);

Future<Object?> _openDialog(UiCall call, UiNode node, UiForm form, Widget content) {
  final title = call.string('title');
  final body = node.fills
      ? content
      : SingleChildScrollView(padding: EdgeInsets.fromLTRB(24, title == null ? 24 : 8, 24, 24), child: content);
  final bar = title == null
      ? null
      : Builder(
          builder: (context) => Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 12, 8),
            child: Row(
              children: [
                Expanded(child: Text(title, style: Theme.of(context).textTheme.titleLarge)),
                CloseButton(onPressed: () => Navigator.maybePop(context)),
              ],
            ),
          ),
        );
  final whole = Column(
    mainAxisSize: node.fills || call.flag('full') ? MainAxisSize.max : MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ?bar,
      if (node.fills) Expanded(child: body) else Flexible(child: body),
    ],
  );
  return showDialog<Object?>(
    context: call.context,
    builder: (_) => call.flag('full')
        ? Dialog.fullscreen(child: SafeArea(child: whole))
        : Dialog(
            clipBehavior: Clip.antiAlias,
            child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 560), child: whole),
          ),
  );
}
