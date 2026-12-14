import 'support/fake_session.dart';

import 'dart:io';

import 'package:ecoquest/models/app_user.dart';
import 'package:ecoquest/models/ecopoint.dart';
import 'package:ecoquest/services/app_services.dart';
import 'package:ecoquest/services/ecopoint_photo_service.dart';
import 'package:ecoquest/services/local_store.dart';
import 'package:ecoquest/widgets/ecopoint_section_editor.dart';
import 'package:ecoquest/widgets/ecopoints_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ecopoint_detail_test.dart' show openDetail, tapVisible;
import 'support/prototype_test_services.dart';

class SectionPhotos extends EcopointPhotoService {
  String? cameraPath = 'camara.jpg';
  String? galleryPath = 'galeria.jpg';
  bool fail = false;
  int persisted = 0;
  @override
  Future<String?> capture() async {
    if (fail) throw StateError('Cámara no disponible');
    return cameraPath;
  }

  @override
  Future<String?> choose() async => galleryPath;
  @override
  Future<String> persist(String sourcePath) async {
    persisted++;
    return 'persistida-$sourcePath';
  }
}

class FailingStore implements LocalStore {
  @override
  Future<String?> read(String key) async => null;
  @override
  Future<void> write(String key, String value) async =>
      throw StateError('Sin almacenamiento');
}

Future<void> edit(WidgetTester tester, String title) =>
    tapVisible(tester, find.byTooltip('Editar $title'));
Future<void> save(WidgetTester tester) =>
    tapVisible(tester, find.text('Guardar cambios'));
Finder modalField(int index) => find
    .descendant(
      of: find.byType(EcopointSectionEditor),
      matching: find.byType(TextFormField),
    )
    .at(index);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets(
    'Ciudadano conserva la vista sin controles y no puede abrir un editor directamente',
    (tester) async {
      final services = testServices();
      await openDetail(tester, services);
      expect(find.text('Modo administrador'), findsNothing);
      expect(find.text('Ver como ciudadano'), findsNothing);
      expect(find.byIcon(Icons.edit_outlined), findsNothing);
      await tester.pumpWidget(
        AppScope(
          services: services,
          child: MaterialApp(
            home: Scaffold(
              body: EcopointSectionEditor(
                ecopointId: 'demo-san-pedro',
                section: EcopointEditSection.about,
                editingAllowed: () => true,
              ),
            ),
          ),
        ),
      );
      expect(
        find.text('Solo el administrador puede editar este ecopunto.'),
        findsOneWidget,
      );
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Guardar cambios'),
            )
            .onPressed,
        isNull,
      );
    },
  );

  testWidgets(
    'Ver como ciudadano oculta controles sin alterar la identidad ni el rol',
    (tester) async {
      final services = testServices(admin: true);
      await openDetail(tester, services);
      final user = services.session.user;
      expect(find.text('Modo administrador'), findsOneWidget);
      expect(find.byIcon(Icons.edit_outlined), findsNWidgets(7));
      await tapVisible(tester, find.text('Ver como ciudadano'));
      expect(find.byIcon(Icons.edit_outlined), findsNothing);
      expect(find.byKey(const ValueKey('edit-photo')), findsNothing);
      expect(services.session.user, same(user));
      expect(services.session.user!.role, UserRole.admin);
      await tapVisible(tester, find.text('Volver a modo administrador'));
      expect(find.byIcon(Icons.edit_outlined), findsNWidgets(7));
    },
  );

  testWidgets(
    'Información general guarda nombre dirección y estado y Cancelar no escribe',
    (tester) async {
      final services = testServices(admin: true);
      await openDetail(tester, services);
      final original = services.ecopoints.findById('demo-san-pedro')!;
      await edit(tester, 'Información general');
      await tester.enterText(modalField(0), 'Cambio descartado');
      await tapVisible(tester, find.text('Cancelar'));
      expect(services.ecopoints.findById(original.id)!.name, original.name);
      await edit(tester, 'Información general');
      await tester.enterText(modalField(0), 'Ecopunto actualizado');
      await tester.enterText(modalField(1), 'Calle actualizada 100');
      await tapVisible(tester, find.text('Ecopunto activo'));
      await save(tester);
      final updated = services.ecopoints.findById(original.id)!;
      expect(updated.name, 'Ecopunto actualizado');
      expect(updated.address, 'Calle actualizada 100');
      expect(updated.isActive, isFalse);
      expect(updated.description, original.description);
      expect(find.text('Ecopunto actualizado'), findsOneWidget);
      expect(find.text('Inactivo'), findsOneWidget);
    },
  );

  testWidgets(
    'Descripción y horarios se guardan por sección y mantienen los otros campos',
    (tester) async {
      final services = testServices(admin: true);
      await openDetail(tester, services);
      await edit(tester, 'Acerca del ecopunto');
      await tester.enterText(modalField(0), '   ');
      await save(tester);
      expect(find.text('Este campo es obligatorio.'), findsOneWidget);
      await tester.enterText(
        modalField(0),
        'Descripción actualizada desde el detalle',
      );
      await save(tester);
      expect(
        find.text('Descripción actualizada desde el detalle'),
        findsOneWidget,
      );
      await edit(tester, 'Horario de atención');
      await tester.enterText(modalField(0), 'Horario actualizado');
      await tester.enterText(
        find.descendant(
          of: find.byKey(const ValueKey('section-day-1')),
          matching: find.byType(TextFormField),
        ),
        '9:00 a 15:00',
      );
      await tester.enterText(
        find.descendant(
          of: find.byKey(const ValueKey('section-day-7')),
          matching: find.byType(TextFormField),
        ),
        'Cerrado',
      );
      await save(tester);
      final updated = services.ecopoints.findById('demo-san-pedro')!;
      expect(updated.description, 'Descripción actualizada desde el detalle');
      expect(updated.dailyOpeningHours[1], '9:00 a 15:00');
      expect(updated.dailyOpeningHours[7], 'Cerrado');
      expect(find.text('Horario: Horario actualizado'), findsOneWidget);
    },
  );

  testWidgets(
    'Materiales permite agregar eliminar y modificar EcoPuntos por kilogramo',
    (tester) async {
      final services = testServices(admin: true);
      await openDetail(tester, services);
      await edit(tester, 'Materiales aceptados');
      await tapVisible(tester, find.widgetWithText(FilterChip, 'Plástico'));
      await tapVisible(
        tester,
        find.widgetWithText(FilterChip, 'Papel y cartón'),
      );
      await tapVisible(tester, find.widgetWithText(FilterChip, 'Vidrio'));
      await save(tester);
      expect(find.text('Selecciona al menos un material.'), findsOneWidget);
      await tapVisible(tester, find.widgetWithText(FilterChip, 'Metal'));
      final rate = find.descendant(
        of: find.byKey(const ValueKey('section-rate-metal')),
        matching: find.byType(TextFormField),
      );
      await tester.enterText(rate, '-4');
      await save(tester);
      expect(find.text('Usa un número mayor o igual a cero.'), findsOneWidget);
      await tester.enterText(rate, '42.5');
      await save(tester);
      final updated = services.ecopoints.findById('demo-san-pedro')!;
      expect(updated.acceptedMaterials, {RecyclingMaterial.metal});
      expect(updated.ecoPointsPerKg, {RecyclingMaterial.metal: 42.5});
      expect(find.text('42.5 EcoPuntos/kg'), findsOneWidget);
    },
  );

  testWidgets('Recomendaciones se agregan editan y eliminan', (tester) async {
    final services = testServices(admin: true);
    await openDetail(tester, services);
    await edit(tester, 'Recomendaciones antes de tu visita');
    await tester.enterText(modalField(0), 'Recomendación editada');
    await tapVisible(tester, find.byTooltip('Eliminar recomendación 2'));
    await tapVisible(tester, find.text('Agregar recomendación'));
    await tester.enterText(modalField(1), 'Recomendación nueva');
    await save(tester);
    expect(services.ecopoints.findById('demo-san-pedro')!.recommendations, [
      'Recomendación editada',
      'Recomendación nueva',
    ]);
    expect(find.text('Recomendación nueva'), findsOneWidget);
  });

  testWidgets('El mapa del editor actualiza coordenadas al guardar', (
    tester,
  ) async {
    final services = testServices(admin: true);
    await openDetail(tester, services);
    final original = services.ecopoints.findById('demo-san-pedro')!;
    await edit(tester, 'Ubicación exacta');
    final mapFinder = find.descendant(
      of: find.byType(EcopointSectionEditor),
      matching: find.byType(EcopointsMap),
    );
    await tester.ensureVisible(mapFinder);
    await tester.pumpAndSettle();
    final map = tester.widget<EcopointsMap>(mapFinder);
    map.onTap!(const LatLng(-13.51, -71.97));
    await tester.pumpAndSettle();
    await save(tester);
    final updated = services.ecopoints.findById(original.id)!;
    expect(updated.latitude, -13.51);
    expect(updated.longitude, -71.97);
    expect(
      tester.widget<EcopointsMap>(find.byType(EcopointsMap)).focus,
      const LatLng(-13.51, -71.97),
    );
  });

  testWidgets(
    'Cámara y galería previsualizan sin guardar hasta confirmar y permiten eliminar',
    (tester) async {
      final photos = SectionPhotos();
      final services = AppServices(
        session: PrototypeSession(),
        photos: photos,
        tileProviderFactory: TestTileProvider.new,
      );
      services.session.signIn('admin@ecoquest.com', 'Admin123');
      await openDetail(tester, services);
      await tapVisible(tester, find.byKey(const ValueKey('edit-photo')));
      await tapVisible(tester, find.text('Tomar fotografía'));
      expect(photos.persisted, 0);
      expect(services.ecopoints.findById('demo-san-pedro')!.photoPath, isNull);
      await tapVisible(tester, find.text('Cancelar'));
      expect(photos.persisted, 0);
      await tapVisible(tester, find.byKey(const ValueKey('edit-photo')));
      await tapVisible(tester, find.text('Seleccionar desde galería'));
      await save(tester);
      expect(
        services.ecopoints.findById('demo-san-pedro')!.photoPath,
        'persistida-galeria.jpg',
      );
      await tapVisible(tester, find.byKey(const ValueKey('edit-photo')));
      await tapVisible(tester, find.text('Tomar fotografía'));
      await save(tester);
      expect(
        services.ecopoints.findById('demo-san-pedro')!.photoPath,
        'persistida-camara.jpg',
      );
      await tapVisible(tester, find.byKey(const ValueKey('edit-photo')));
      await tapVisible(tester, find.text('Eliminar fotografía'));
      await save(tester);
      expect(services.ecopoints.findById('demo-san-pedro')!.photoPath, isNull);
      expect(photos.persisted, 2);
    },
  );

  testWidgets(
    'Error o cancelación de cámara conserva la foto y admite reintento',
    (tester) async {
      final photos = SectionPhotos()..fail = true;
      final services = AppServices(
        session: PrototypeSession(),
        photos: photos,
        tileProviderFactory: TestTileProvider.new,
      );
      services.session.signIn('admin@ecoquest.com', 'Admin123');
      await openDetail(tester, services);
      await tapVisible(tester, find.byKey(const ValueKey('edit-photo')));
      await tapVisible(tester, find.text('Tomar fotografía'));
      expect(
        find.textContaining('No se pudo abrir la cámara.'),
        findsOneWidget,
      );
      photos.fail = false;
      photos.cameraPath = null;
      await tapVisible(tester, find.text('Tomar fotografía'));
      await tapVisible(tester, find.text('Cancelar'));
      expect(services.ecopoints.findById('demo-san-pedro')!.photoPath, isNull);
      expect(photos.persisted, 0);
    },
  );

  testWidgets('Perder el rol con un editor abierto deshabilita el guardado', (
    tester,
  ) async {
    final services = testServices(admin: true);
    await openDetail(tester, services);
    final original = services.ecopoints.findById('demo-san-pedro')!;
    await edit(tester, 'Acerca del ecopunto');
    await tester.enterText(modalField(0), 'Cambio sin permiso');
    services.session.signIn('alex@ecoquest.com', 'Ecoquest123');
    await tester.pumpAndSettle();
    expect(
      find.text('Solo el administrador puede editar este ecopunto.'),
      findsOneWidget,
    );
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Guardar cambios'),
          )
          .onPressed,
      isNull,
    );
    expect(
      services.ecopoints.findById(original.id)!.description,
      original.description,
    );
  });

  testWidgets(
    'Un fallo de almacenamiento no cierra el editor ni cambia los datos',
    (tester) async {
      final services = AppServices(
        session: PrototypeSession(),
        store: FailingStore(),
        tileProviderFactory: TestTileProvider.new,
      );
      services.session.signIn('admin@ecoquest.com', 'Admin123');
      await openDetail(tester, services);
      final original = services.ecopoints.findById('demo-san-pedro')!;
      await edit(tester, 'Acerca del ecopunto');
      await tester.enterText(modalField(0), 'Cambio fallido');
      await save(tester);
      expect(
        find.textContaining('No se pudieron guardar los cambios.'),
        findsOneWidget,
      );
      expect(
        services.ecopoints.findById(original.id)!.description,
        original.description,
      );
      expect(find.byType(EcopointSectionEditor), findsOneWidget);
    },
  );

  testWidgets(
    'Editor y vista previa se adaptan a pantalla pequeña con teclado y texto ampliado',
    (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      tester.view.viewInsets = const FakeViewPadding(bottom: 220);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);
      await openDetail(tester, testServices(admin: true), textScale: 1.5);
      await edit(tester, 'Información general');
      await tester.enterText(modalField(0), 'Nombre actualizado');
      await save(tester);
      expect(find.text('Nombre actualizado'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  test('Los cambios simultáneos por sección se combinan y persisten para el ciudadano', () async {
    final services = testServices(admin: true);
    await services.ecopoints.load();
    final original = services.ecopoints.findById('demo-san-pedro')!;
    await Future.wait([
      services.ecopoints.updateSection(
        original.id,
        (point) => point.copyWith(name: 'Nombre combinado'),
      ),
      services.ecopoints.updateSection(
        original.id,
        (point) => point.copyWith(description: 'Descripción combinada'),
      ),
    ]);
    final fresh = testServices();
    await fresh.ecopoints.load();
    final updated = fresh.ecopoints.findById(original.id)!;
    expect(updated.name, 'Nombre combinado');
    expect(updated.description, 'Descripción combinada');
    expect(updated.dailyOpeningHours, original.dailyOpeningHours);
    expect(
      () => fresh.ecopoints.updateSection(
        original.id,
        (point) => point.copyWith(name: 'No autorizado'),
      ),
      throwsStateError,
    );
  });

  test('La fotografía se copia a documentos y persiste al recargar tras eliminar el archivo temporal', () async {
    final directory = await Directory.systemTemp.createTemp(
      'ecoquest-detail-photo-',
    );
    addTearDown(() => directory.delete(recursive: true));
    final source = await File(
      '${directory.path}/temporal.png',
    ).writeAsBytes(await File('assets/images/login_banner.png').readAsBytes());
    final photos = EcopointPhotoService(
      documentsDirectory: () async => Directory('${directory.path}/documentos'),
    );
    final saved = await photos.persist(source.path);
    final expected = await source.readAsBytes();
    await source.delete();
    final services = testServices(admin: true);
    await services.ecopoints.updateSection(
      'demo-san-pedro',
      (point) => point.copyWith(photoPath: saved),
    );
    final citizen = testServices();
    await citizen.ecopoints.load();
    final path = citizen.ecopoints.findById('demo-san-pedro')!.photoPath!;
    expect(path, contains('ecopoint_photos'));
    expect(await File(path).readAsBytes(), expected);
  });
}
