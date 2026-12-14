# Verificación del primer release

Fecha: 13 de diciembre de 2026, America/Lima. Repositorio autorizado: https://github.com/RensoRivas/EcoQuest.git, rama `main`.

## Ejecución local sobre la entrega

Se ejecutó la aplicación con el banner original provisional incluido en su ruta habitual. El recurso anterior de Pinterest está conservado en privado y excluido del repositorio.

| Comprobación | Resultado real |
| --- | --- |
| `flutter analyze` | Salida 0, sin observaciones |
| `flutter test --reporter json` | Salida 0, **202 aprobadas, 0 fallidas, 0 omitidas** |
| `node --test supabase/deploy/evidence-values.test.mjs` | Salida 0, **6 aprobadas, 0 fallidas, 0 omitidas** |
| `flutter build apk --debug` | Salida 0, APK generado |

Total de estas baterías: **208 pruebas aprobadas, 0 fallidas y 0 omitidas**. El reporter Flutter registra además 23 eventos internos de carga; no se cuentan como pruebas funcionales. Los logs completos permanecen en `.publication-work/`, fuera de Git. El APK local es `build/app/outputs/flutter-apk/app-debug.apk` y no se publica en el repositorio de código.

## Revisión del contenido

- Las siete migraciones canónicas se contrastan byte a byte mediante SHA-256 con el manifiesto validado. No se ejecutan migraciones.
- Los 127 archivos de aplicación, pruebas y configuración comparados con la implementación previa permanecen idénticos. El recurso provisional es el cambio visual expresamente autorizado.
- [STAGED_REVIEW.json](STAGED_REVIEW.json) y [STAGED_FILES.txt](STAGED_FILES.txt) registran el índice anterior al commit; [STAGED_SECRET_SCAN.json](STAGED_SECRET_SCAN.json), el escaneo independiente con Gitleaks.
- No se incluyen claves privadas, respaldos, configuraciones personales, paquetes compilados ni la imagen restringida. El noreply de Git preserva el correo privado del autor.

Esta evidencia corresponde al estado previo al primer commit y push autorizados. La comprobación posterior contrasta el SHA de `origin/main` con el commit local y consulta los archivos públicos. No se presupone publicado el código antes de realizar ese paso.

## Límites

No se ejecutaron pruebas nativas de integración en Android durante esta publicación ni pruebas que escriban en Supabase Cloud. La aceptación de los flujos reales de correo/sesión en Android sigue pendiente. Los módulos de negocio continúan usando almacenamiento local. Los informes históricos de SQL y Auth no representan nuevas ejecuciones remotas en esta etapa.
