# EcoQuest: cierre de permisos y preparación de aceptación Android

Fecha: 13 de diciembre de 2026, America/Lima. Proyecto local exclusivo: `E:\EcoQuest\ecoquest`. Destino remoto consultado explícitamente: `stbdmqbhjwwzixivehdn`, Ecoquest.

## Resultado actual

**La auditoría de privilegios está cerrada y se volvió a comprobar sin discrepancias. La aplicación está preparada para la prueba manual, pero no hay ningún dispositivo Android conectado/en ejecución. No se inició la aplicación ni se consumió la invitación.**

Esta ejecución realizó solo consultas remotas de lectura y cambios locales en herramientas de auditoría/documentación. No ejecutó migraciones, RPC de negocio, creación de usuarios, asignación de administradores, cambios de Auth/SMTP ni configuración remota. No modificó Dart, interfaces, Gradle, NDK, Android ni ATARAXIA.

## Permisos comprobados

La auditoría ya había quedado cerrada en `supabase/deploy/INFORME_FINAL_PRIVILEGIOS.md`; esta ejecución confirma el estado actual después de existir el usuario invitado. No se reutilizaron resultados antiguos como si fueran consultas actuales.

Se consultaron ACL reales, privilegios efectivos, herencia y PUBLIC con `pg_class.relacl`, `pg_attribute.attacl`, `pg_namespace.nspacl`, `pg_proc.proacl` y las funciones de comprobación de PostgreSQL. La matriz efectiva coincide con los grants de 005 y con la referencia local auditada.

| Batería de lectura | Aprobadas | Fallidas |
|---|---:|---:|
| Privilegios, RLS, funciones y esquemas | 27 | 0 |
| Lecturas concretas de Auth y provisión de datos | 6 | 0 |
| Total de esta comprobación | 33 | 0 |

No quedan comprobaciones pendientes de ACL dentro de estas baterías. Esto no equivale a una prueba REST con JWT del usuario invitado, que sigue pendiente de la aceptación manual. Las 202 pruebas Flutter anteriores no se repitieron ni se suman a este total.

Para `authenticated` se confirmó USAGE en `ecoquest`, SELECT de tabla y SELECT efectivo de cada columna que solicita el adaptador Flutter:

| Tabla | Columnas utilizadas | Política SELECT |
|---|---|---|
| ecoquest.profiles | id, display_name, status | Perfil propio (`id = auth.uid()`) o administrador |
| ecoquest.user_roles | user_id, role | Rol propio (`user_id = auth.uid()`) o administrador |

RLS está habilitado en ambas tablas. No se permite modificar directamente identidad, estado de cuenta o rol. La edición de display_name se mantiene como el grant esperado del perfil propio. Anon carece de acceso a estos esquemas/tablas/columnas. Service_role tampoco tiene esos grants propios en el diseño actual, pese a su atributo BYPASSRLS; Flutter opera con clave publicable y JWT de authenticated, no con service_role.

Se confirmaron las protecciones contra escritura directa de roles, saldo/ledger, acreditaciones, stock y estados administrativos. `ecoquest_private` permanece fuera de Data API; su USAGE para authenticated y sus cinco helpers ejecutables coinciden con 005 y no conceden acceso a las tablas privadas.

El recuento actual mostró **un usuario Auth**, cero usuarios sin perfil, cero sin rol y cero sin cuenta de puntos. Esto verifica la provisión de filas necesarias, sin consultar correos, UUID personales, contraseñas ni enlaces de invitación. No confirma todavía el resultado de login o verificación de correo del usuario.

Se corrigió una suposición histórica del script de auditoría: ya no exige que Auth esté vacío. Acepta el usuario legítimo existente y registra el recuento; no considera la presencia de ese usuario una vulnerabilidad. También permite una carpeta de evidencia nueva para preservar las capturas anteriores.

Evidencias nuevas, exclusivamente de lectura:

- [Resultado de 27 comprobaciones](../../supabase/deploy/evidence/auth-readiness-20261213/privileges-summary.json).
- [ACL actuales](../../supabase/deploy/evidence/auth-readiness-20261213/privileges-remote.json).
- [Lecturas de profiles/user_roles y recuentos](../../supabase/deploy/evidence/auth-readiness-20261213/auth-reads.json).
- [Seis comprobaciones específicas](../../supabase/deploy/evidence/auth-readiness-20261213/auth-readiness-summary.json).
- [Diff de Data API, sin aplicar cambios](../../supabase/deploy/evidence/auth-readiness-20261213/privileges-api-config.json).

No se encontraron problemas que requieran una corrección remota; no se aplicó ninguna.

## Dispositivos y compilación preparada

`flutter devices` detectó únicamente Chrome y Edge. `adb devices -l` no mostró dispositivos, ni siquiera pendientes de autorización. `flutter emulators` encontró el AVD configurado **Medium_Phone_API_37.0**, todavía sin iniciar.

Evidencias: [dispositivos](evidence/devices-before-acceptance.json), [emulador configurado](evidence/emulators-before-acceptance.txt).

APK existente, verificado sin recompilar ni instalar:

`E:\EcoQuest\ecoquest\build\app\outputs\flutter-apk\app-debug.apk`

SHA-256: `1815e1c30d4f97907289a5a8b6c15ff259127633f7d2275f9d57f60171053091`. Corresponde a la compilación con 202 pruebas aprobadas. La URL y la clave publicable ya están configuradas; no es necesario introducir claves privadas para ejecutarlo.

## Preparación de ejecución — comandos NO ejecutados

Elegir un teléfono Android con Gmail resulta más directo para usar el correo existente. Conectar por USB, activar depuración USB y aceptar la autorización del equipo. Después ejecutar `flutter devices` para obtener el ID real. No utilizar Chrome/Edge para esta prueba del callback Android.

Como alternativa, iniciar el emulador configurado cuando se decida continuar:

```powershell
Set-Location E:\EcoQuest\ecoquest
flutter emulators --launch Medium_Phone_API_37.0
flutter devices
```

El emulador debe disponer de acceso a Gmail en el propio Android. No se inició ni se configuró una cuenta de Google durante esta revisión. El ID del AVD no es necesariamente el ID que devuelve `flutter devices`; utilizar el segundo en los pasos siguientes.

Para preparar una actualización del APK conservando datos y evitar un reemplazo destructivo automático, el procedimiento propuesto es:

```powershell
$ecoquestAdb = Join-Path $env:LOCALAPPDATA 'Android\sdk\platform-tools\adb.exe'
$ecoquestDeviceId = Read-Host 'ID Android confirmado en flutter devices'
& $ecoquestAdb -s $ecoquestDeviceId shell pm path com.example.ecoquest
& $ecoquestAdb -s $ecoquestDeviceId install -r 'E:\EcoQuest\ecoquest\build\app\outputs\flutter-apk\app-debug.apk'
if ($LASTEXITCODE -ne 0) { throw 'Instalación detenida. Conservar la app y sus datos; revisar el error antes de continuar.' }
& $ecoquestAdb -s $ecoquestDeviceId shell am start -n com.example.ecoquest/.MainActivity
```

Si existe incompatibilidad de firma o versión, detenerse; no desinstalar, no usar pm clear y no borrar datos para forzar la instalación. No se realizaron esos comandos de instalación/inicio en esta ejecución. Para observar la aplicación debug ya instalada puede utilizarse posteriormente `flutter attach -d <ID_ANDROID>`, sin repetir una instalación automática.

## Prueba manual de la invitación existente

Los siguientes pasos son el plan de aceptación; **no fueron ejecutados**. Abrir el enlace y guardar una contraseña cambia el estado Auth del usuario por su acción manual. No se automatizará ni se probará el enlace con navegador, curl, adb o herramientas de inspección.

1. Instalar/actualizar y abrir esta compilación en el Android elegido. Comprobar que aparece el acceso de EcoQuest y que el dispositivo tiene Internet. No pulsar Crear cuenta.
2. En ese mismo Android, abrir Gmail con el destinatario de la invitación existente. Pulsar manualmente el botón de aceptación una sola vez. No compartir el enlace completo, tokens, código de correo o contraseña en el chat ni en registros.
3. Comprobar que se abre EcoQuest y se presenta **Establecer contraseña**, antes del inicio. Registrar si Android no ofrece abrir EcoQuest o si aparece un error de enlace. No fabricar un callback manual para simular una aceptación correcta.
4. Introducir y confirmar una contraseña propia con al menos ocho caracteres, mayúscula, minúscula, número y símbolo. Pulsar Guardar contraseña. Si el servidor requiere reautenticación, usar el código recibido por correo en el campo previsto; no cambiar la política del servidor para evitarla.
5. Comprobar que se accede al inicio y que Perfil muestra el correo de la cuenta real y su rol existente. La aceptación no debe asignar administración. Comprobar, por un operador autorizado en Authentication → Users, que el correo quedó verificado.
6. Como comprobación posterior manual, cerrar sesión y volver a entrar con ese correo y la contraseña establecida. La verificación de persistencia al reiniciar y renovación del token puede realizarse después como un caso separado, sin borrar datos.

Si el enlace ya fue consumido o caducó, registrar el mensaje y detener esa prueba. No crear otra cuenta ni reenviar invitaciones automáticamente: el reenvío al usuario existente se decide por separado. Si falla la carga del perfil/rol tras aceptar el enlace, conservar el mensaje en español sin adjuntar tokens; se deberá contrastar la petición con JWT real y RLS, sin ampliar grants por inferencia.

El comportamiento esperado sigue la [configuración oficial de deep links móviles de Supabase](https://supabase.com/docs/guides/auth/native-mobile-deep-linking?platform=flutter). No debe confundirse un correo entregado con la finalización de la aceptación en la aplicación.

## Punto de parada

Permisos preparados y verificados; APK disponible; falta conectar un Android o iniciar el AVD y realizar la aceptación por acción del titular. **Se presentan estos resultados antes de continuar.** No se iniciaron dispositivos, no se instaló/inició EcoQuest, no se abrió Gmail y no se consumió el enlace.

Archivos locales de esta etapa: `supabase/deploy/auth_read_permissions.sql`, actualización de `review-privileges.mjs`, nueva carpeta de evidencias `auth-readiness-20261213`, `docs/auth/verify-readiness.mjs`, inventario de dispositivos/emulador y este informe. Los archivos de Flutter y el diseño permanecen intactos.
