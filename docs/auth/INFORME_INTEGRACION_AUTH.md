# Integración Flutter con Supabase Auth — EcoQuest

Fecha de cierre: 13 de diciembre de 2026, America/Lima. Proyecto exclusivo: `E:\EcoQuest\ecoquest`. Supabase: `stbdmqbhjwwzixivehdn`.

## Resultado y alcance

La autenticación de producción quedó conectada al SDK de Supabase: inicio de sesión, registro con confirmación, callbacks, invitaciones, recuperación, cambio de contraseña y cierre de sesión. Se conserva el tema, la estructura y los componentes de las pantallas existentes; se actualizaron los textos del prototipo y se reutilizó el formulario de contraseña para los flujos nuevos. La implementación está verificada mediante pruebas locales, HTTP interceptado y compilación Android. **No se declara probado el flujo completo con cuentas/correos reales en un dispositivo Android.**

Al retomar se revisaron los archivos y registros existentes, sin volver a generar la implementación. Ya había una batería de 205 casos aprobados y un APK previo; quedaba una observación de estilo y generar la evidencia final. Se corrigió la observación y se detectaron tres pruebas duplicadas de callback/renovación: se conservó una copia de cada caso. El total final es **202 casos únicos**, sin sumar ejecuciones anteriores ni la auditoría SQL.

## Resultados finales ejecutados

| Control | Resultado |
|---|---|
| `flutter analyze` | Aprobado: No issues found |
| `flutter test --no-pub --reporter json` | 202 aprobadas, 0 fallidas, 0 omitidas |
| `flutter build apk --debug --no-pub` | Aprobado |
| Deep link en manifiesto Android fusionado | Confirmado |
| SHA-256 de las siete migraciones | Sin cambios |
| `android/app/build.gradle.kts` frente a la captura previa | Sin cambios |

Las pruebas nuevas específicas de Auth son **46**: 29 del controlador/sesión, 12 del adaptador SDK con HTTP interceptado y cinco de widgets. Las otras 156 cubren módulos y validaciones existentes, con fixtures explícitas. Las pruebas de integración nativa de `integration_test/` no forman parte de `flutter test` y no se ejecutaron en Android en este alcance.

Evidencias:

- [Resumen verificable, desglose por archivo y hashes](evidence/RESULTADOS.json).
- [Análisis final](evidence/analyze-deduplicated-final.log).
- [Resultados JSON de pruebas](evidence/flutter-tests-deduplicated-final.jsonl).
- [Compilación final](evidence/build-debug-deduplicated-final.log).
- [Comprobación pública de conectividad de solo lectura](evidence/read-only-cloud-check.json).

APK debug: `E:\EcoQuest\ecoquest\build\app\outputs\flutter-apk\app-debug.apk`.

SHA-256: `1815e1c30d4f97907289a5a8b6c15ff259127633f7d2275f9d57f60171053091`. Tamaño: 247642676 bytes. Es una compilación debug, no un release firmado para distribución. No se instaló ni desinstaló la aplicación ni se alteraron datos del emulador.

## Funcionalidades implementadas

### Inicialización, sesión y permisos

- Inicialización de `supabase_flutter` con la URL fija del proyecto correcto y su clave publicable, obtenida mediante consulta CLI de lectura. Puede sustituirse con `--dart-define=SUPABASE_PUBLISHABLE_KEY=...`; el arranque rechaza claves que no sean del tipo publicable. No se incorporaron claves secretas, service_role ni credenciales privadas a Flutter.
- Sesiones y verificador PKCE almacenados mediante `flutter_secure_storage`, sin utilizar preferencias sin protección para los tokens. Se configuró `allowBackup=false` en el manifiesto para evitar restaurar credenciales cifradas sin la clave de su dispositivo. Esto no elimina registros ni archivos locales existentes.
- Restauración de sesión y consulta de perfil/estado en `ecoquest.profiles`; rol leído desde `ecoquest.user_roles`. Los metadatos enviados por el cliente no se usan para conceder administración.
- Si falta la confirmación, el perfil está deshabilitado, el rol es desconocido o falla la consulta de permisos, no se concede acceso a las pantallas autenticadas. Se vuelve a consultar al recibir eventos de sesión y al reanudar la aplicación.
- El contrato `PrototypeSession` conserva su nombre para no reescribir los repositorios existentes, pero ahora es abstracto y no contiene cuentas simuladas. Producción utiliza `SupabaseSession`. Las cuentas falsas están exclusivamente en `test/support/` y se inyectan en las pruebas.

### Registro y enlaces

- Registro mediante `signUp`, con nombre en `full_name`, correo normalizado y `emailRedirectTo: ecoquest://auth-callback`. No se asigna ningún rol desde el formulario. El mensaje solicita confirmar el correo, sin afirmar que ya existe una sesión ni revelar si un correo está registrado.
- Android registra VIEW/DEFAULT/BROWSABLE para esquema `ecoquest` y host `auth-callback`. Se desactiva el manejador de deep links predeterminado de Flutter para que el SDK procese la autenticación.
- El filtro de callback rechaza esquemas, hosts, rutas y estructuras no admitidos. El SDK realiza el intercambio/verificación de tokens o código PKCE; el URI por sí solo no concede acceso.
- Confirmación: tras verificar sesión, perfil y rol se accede al inicio. Invitación/recuperación: se muestra el formulario reutilizado para establecer contraseña, antes de acceder al inicio. El estado pendiente se conserva ligado al UUID del usuario en almacenamiento protegido.
- Un enlace nuevo oculta la identidad anterior mientras se verifica. Una renovación de la sesión anterior no se trata como aceptación del enlace. Se manejan errores, caducidad y un límite de espera de callback de 30 segundos.

### Contraseñas, recuperación y salida

- Registro y contraseñas nuevas requieren ocho caracteres como mínimo, mayúscula ASCII, minúscula ASCII, número y un símbolo permitido. Los indicadores existentes reflejan los cinco requisitos con el mismo estilo.
- El botón existente de recuperación utiliza el correo introducido y llama a `resetPasswordForEmail` con el deep link configurado. Muestra una respuesta genérica para evitar enumeración de cuentas.
- En un cambio desde perfil se exige contraseña actual y una contraseña nueva diferente. La actual se verifica con un cliente efímero, sin persistirla ni reemplazar la sesión original. Se envía también `current_password` a `updateUser`.
- Si el servidor exige reautenticación, el formulario solicita el envío del código mediante el SDK y permite introducir el nonce para repetir la actualización. No se cambió la política remota ni se omitió la validación del servidor.
- En invitación/recuperación no se pide una contraseña anterior que el usuario podría no conocer; se exige una sesión obtenida por el flujo de correo verificado y la contraseña nueva válida.
- Al salir se invalida inmediatamente la identidad de la aplicación y se solicita cierre de la sesión actual (`local`), sin cerrar deliberadamente otros dispositivos. Se limpia el almacenamiento local de sesión incluso si falla la petición. Si falla la revocación remota se comunica el error; no se afirma que el JWT emitido deje de ser válido inmediatamente en todos los servidores.
- Los errores de Auth, perfil, conexión y espera se traducen al español sin mostrar tokens, URLs completas del callback ni detalles privados del servidor. El logging de depuración del SDK está deshabilitado en la inicialización.

## Qué se probó realmente

Los casos del controlador comprobaron identidad y rol de servidor, rechazo de metadatos administrativos falsificados, cuentas inactivas/no confirmadas, errores de perfil, registro pendiente, recuperación, invitación, restauración de marcador, verificación de contraseña actual, nonce, salida y respuestas tardías que no deben resucitar una sesión cerrada.

Los casos del adaptador ejecutaron el SDK real con `MockClient`: endpoints y payloads de login/signup/recovery, esquema `ecoquest` al consultar perfil/rol, actualización de contraseña con current_password/nonce, cliente efímero y alcance de logout. También intercambiaron callbacks signup/invite/recovery y un código PKCE contra respuestas HTTP interceptadas. No se usaron cuentas reales ni peticiones de escritura a Cloud.

Los widgets comprobaron acceso al inicio tras perfil verificado, recuperación desde el botón existente, formulario de contraseña antes del inicio, campo de reautenticación y desplazamiento del formulario en una pantalla de 320 × 568. Las demás pruebas existentes siguieron verificando sus módulos con sesiones de prueba inyectadas.

Durante la implementación se corrigieron incompatibilidades de fixtures JSON con el SDK, respuestas HTTP simuladas incompletas, falta de almacén PKCE de prueba, espera de callbacks en pruebas de widgets, expectativas antiguas de contraseñas/textos y observaciones del analizador. Se añadieron regresiones para renovación durante invitación y para impedir que `userUpdated` restaure un marcador de recuperación ya completado. Las ejecuciones fallidas anteriores se conservaron como evidencia; no son el resultado final.

La única comprobación de conectividad Cloud fue un GET de configuración pública de Auth con respuesta HTTP 200; no equivale a una prueba de login, recepción de correo o persistencia nativa. Al retomar no se efectuó ninguna operación remota adicional.

## Archivos creados y modificados

Nuevos de producción:

- `lib/services/auth_config.dart`, `auth_backend.dart`, `auth_callback.dart`, `auth_errors.dart`, `secure_auth_storage.dart`, `supabase_session.dart`.
- `lib/widgets/auth_navigation.dart`, que incluye el acceso al formulario reutilizado de establecimiento de contraseña.

Existentes modificados:

- `lib/main.dart`, `lib/routes/app_routes.dart`, `lib/services/app_services.dart`, `lib/services/prototype_session.dart`.
- `lib/screens/login_screen.dart`, `register_screen.dart`, `profile_screen.dart`.
- `lib/core/validators.dart`, `lib/widgets/password_requirements.dart`, `profile_password_dialog.dart`.
- `pubspec.yaml` y `pubspec.lock`: SDK Supabase y almacenamiento protegido; `http` como dependencia de desarrollo para interceptar peticiones en pruebas.
- `android/app/src/main/AndroidManifest.xml`: callback, propietario del manejo de enlaces y configuración de backup de credenciales. Se regeneraron los registros de plugins correspondientes a las dependencias nuevas; no se editaron versiones de Gradle, SDK o NDK.

Pruebas/documentación:

- Nuevos `test/supabase_auth_test.dart`, `auth_sdk_adapter_test.dart`, `auth_widgets_test.dart`.
- Nuevos `test/support/fake_auth_backend.dart` y `fake_session.dart`; el segundo conserva las fixtures que antes estaban en producción.
- Pruebas existentes de repositorios/pantallas y harness de `integration_test/` adaptados a inyectar explícitamente la sesión falsa. Esto no los convierte en pruebas Cloud ni autoriza ejecutarlos contra Cloud.
- Este informe, `collect-results.mjs` y registros bajo `docs/auth/evidence/`.

La lista de archivos existentes cambiados respecto a la captura anterior está en RESULTADOS.json. Las siete migraciones y sus respaldos permanecen intactos. No se modificó ATARAXIA ni se eliminaron datos. No se asignaron administradores ni se crearon usuarios remotos. No se modificaron Auth, SMTP, RLS, buckets o Data API remotos.

## Pendientes y límites

No hay pruebas automatizadas fallidas u omitidas en la batería final. Quedan **seis escenarios de verificación real**, que requieren una siguiente etapa autorizada:

1. Login, logout y permisos por rol con cuentas reales aprobadas.
2. Registro y confirmación por correo reales, solo cuando se autorice crear cuentas.
3. Abrir la invitación existente desde Gmail en Android con esta nueva compilación instalada.
4. Recuperación y enlaces inválidos/caducados en Android.
5. Cambio real de contraseña y nonce recibido por SMTP, sin afectar cuentas fuera del alcance autorizado.
6. Persistencia cifrada nativa, renovación del token, reinicio y falta de conexión en un dispositivo Android.

Estos escenarios no se declaran aprobados por las pruebas simuladas ni por la compilación. No se debe reutilizar automáticamente un enlace ya consumido o caducado de la prueba anterior.

Los repositorios de ecopuntos, guía, recolecciones, puntos, recompensas y perfil siguen utilizando su almacenamiento local existente: esta entrega integra **Auth**, no completa la migración de todos los módulos a Cloud. Los registros locales con IDs del prototipo se conservan sin reasignarlos automáticamente a UUID de usuarios reales. El nombre y la fotografía editados localmente continúan siendo datos locales del perfil; las contraseñas ya se gestionan mediante Auth en producción.

La implementación puede pasar a la verificación controlada con dispositivos/cuentas reales, pero no se presenta como una integración de producción validada de extremo a extremo.
