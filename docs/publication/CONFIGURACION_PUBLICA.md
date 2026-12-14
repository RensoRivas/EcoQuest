# Configuración para desarrollar desde un clon

No se necesitan credenciales privadas para resolver dependencias, analizar, probar o compilar EcoQuest. Las pruebas de Flutter inyectan sus sesiones/backend y no necesitan usuarios de Supabase.

## Variables que sí admite el código actual

Flutter no carga `.env` automáticamente. `--dart-define-from-file` permite proporcionar el archivo de configuración al compilar/ejecutar:

```powershell
Copy-Item .env.example .env
# Editar .env con la clave PUBLICABLE del proyecto autorizado.
flutter run -d ID_ANDROID --dart-define-from-file=.env
```

La variable admitida por Auth es `SUPABASE_PUBLISHABLE_KEY`. El proveedor de mapas admite opcionalmente `OSM_TILE_URL`; cambiarlo requiere revisar también atribución y política del proveedor.

**Límite actual importante:** la URL de Supabase está fijada en `lib/services/auth_config.dart`. No hay una variable SUPABASE_URL implementada. Para usar otro proyecto, el desarrollador debe actualizar esa constante y proporcionar la clave publicable que corresponda. La comprobación de contraseña actual utiliza la misma configuración. No basta con cambiar únicamente la clave. Esta auditoría no modifica ese comportamiento.

La configuración incluida apunta al proyecto del titular. No realizar registros, recuperaciones, invitaciones, cambios de contraseña, migraciones ni pruebas con escrituras en ese proyecto sin autorización. Para una demostración pública se recomienda preparar un backend dedicado antes de compartir acceso a usuarios externos.

## Backend propio

Crear/configurar un Supabase propio es una tarea separada de clonar la aplicación:

1. Revisar las siete migraciones canónicas en `supabase/migrations`.
2. Aplicar 001–005 en un destino nuevo y autorizado, respetando su propietario/grants.
3. Crear los buckets privados ecoquest-avatars, ecoquest-ecopoints y ecoquest-rewards: 5242880 bytes; image/jpeg, image/png, image/webp.
4. Aplicar 006 y después 007.
5. Exponer ecoquest en Data API; nunca ecoquest_private. Mantener grants explícitos y RLS.
6. Configurar Auth con confirmación de correo y el retorno Android ecoquest://auth-callback. Configurar el SMTP desde el panel de Supabase si corresponde, fuera del cliente Flutter.
7. Definir las cuentas y administración mediante un procedimiento del operador, no mediante metadatos enviados desde el cliente.

No se incluyen contraseñas de DB, service_role, claves sb_secret_, tokens CLI ni contraseñas de Brevo en `.env.example`, ni deben suministrarse como dart-define. Esos valores no pertenecen a una aplicación distribuida.

Los scripts de `supabase/deploy` e informes registran el despliegue del titular: revisar y adaptar su destino, no ejecutarlos a ciegas. Los workdirs, vínculos CLI y secretos locales están excluidos. `stage.mjs` puede regenerar copias desde las migraciones canónicas; las copias de trabajo no se publican.

## Datos y pruebas

Solo Auth se conecta actualmente a Cloud desde Flutter. Los repositorios de negocio y la edición de nombre/foto conservan su almacenamiento local. No se importan automáticamente registros del prototipo a una cuenta real.

Los tests de `test/` usan cuentas ficticias únicamente como fixtures; no son cuentas válidas de producción. Las auditorías PostgreSQL/HTTP históricas se ejecutaron en entornos aislados y sus datos/credenciales no se distribuyen. El arnés SQL nativo documentado en `supabase/audit/README.md` es específico de Windows. Las auditorías HTTP locales requieren preparar un stack y estado nuevo; los workdirs privados de otra máquina no son una configuración reutilizable.
