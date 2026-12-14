import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../models/recycling_guide.dart';
import 'local_store.dart';
import 'prototype_session.dart';
import 'recycling_guide_data.dart';

class RecyclingGuideRepository extends ChangeNotifier {
  RecyclingGuideRepository({required this.session, required this.store});
  final PrototypeSession session;
  final LocalStore store;
  static const storageKey = 'ecoquest_recycling_guide_v1';
  GuideDocument _document = RecyclingGuideData.document;
  GuideDocument get document => _document;
  bool _loaded = false;
  Future<void>? _loading;
  Future<void> _pending = Future.value();

  Future<void> load() {
    if (_loaded) return Future.value();
    return _loading ??= _load().whenComplete(() => _loading = null);
  }

  Future<void> _load() async {
    final raw = await store.read(storageKey);
    final next = raw == null
        ? RecyclingGuideData.document
        : GuideDocument.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    _validate(next);
    _document = next;
    _loaded = true;
    notifyListeners();
  }

  /// Serializa las escrituras y aplica cada cambio al contenido actual.
  Future<void> update(
    GuideDocument Function(GuideDocument) change, {
    required bool Function() editingAllowed,
  }) {
    final userId = session.user?.id;
    void authorize() {
      if (!session.isAdmin || session.user?.id != userId || !editingAllowed()) {
        throw StateError('Solo el administrador puede editar la guía.');
      }
    }

    final operation = _pending.then((_) async {
      authorize();
      await load();
      authorize();
      final next = change(_document);
      _validate(next);
      await store.write(storageKey, jsonEncode(next.toJson()));
      _document = next;
      notifyListeners();
    });
    _pending = operation.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return operation;
  }

  static void _validate(GuideDocument document) {
    void requiredText(String text) {
      if (text.trim().isEmpty) {
        throw const FormatException('Completa los campos obligatorios.');
      }
    }

    requiredText(document.educationTitle);
    requiredText(document.educationDescription);
    if (document.categories.length != GuideMaterial.values.length ||
        document.categories.map((c) => c.material).toSet().length !=
            GuideMaterial.values.length) {
      throw const FormatException(
        'La guía debe contener las cinco categorías.',
      );
    }
    for (final category in document.categories) {
      requiredText(category.name);
      requiredText(category.summary);
      requiredText(category.description);
      for (final waste in category.accepted) {
        requiredText(waste.name);
        requiredText(waste.description);
      }
      for (final warning in category.warnings) {
        requiredText(warning);
      }
    }
  }
}
