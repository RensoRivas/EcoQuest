# Preparación del despliegue controlado — EcoQuest

Estado: **preparado localmente; ejecución remota bloqueada hasta autorización**.
Fecha: 13 de diciembre de 2026, America/Lima.

## Evidencia y estado real

Se revisó `../audit/integration/INFORME_INTEGRACION.md`: 28 integraciones reales y 65 regresiones SQL aprobadas. No se han repetido ni presentado como pruebas Cloud. Se verificaron los SHA-256 de las siete migraciones canónicas contra la captura auditada: coinciden. `migration-manifest.json` conserva ese manifiesto.

La CLI 3.6.0 respondió correctamente a las consultas de ayuda. La consulta de lectura `projects list` falló por falta de sesión: `Access token not provided`. **No están comprobados todavía Project Ref, organización, nombre, región, plan, estado, tablas ni historial remoto.** No se ha vinculado un destino ni ejecutado escritura remota. La ausencia de credenciales no demuestra que el destino esté vacío.

Se inicializó únicamente `cloud/`, un workdir CLI separado del stack de auditoría. Contiene copias verificadas de 001–005; 006 y 007 aún no están disponibles para ejecutarse allí. El `config.jsonc` generado es una configuración local, no la configuración efectiva de Cloud; no debe publicarse mediante `config push`. No se arrancará otro stack local desde esta carpeta.

## 1. Intervención necesaria: login y destino

Ejecutar en una terminal propia, sin compartir tokens, contraseñas ni capturas con claves:

```powershell
Set-Location E:\EcoQuest\ecoquest
npx.cmd --yes supabase@3.6.0 login
npx.cmd --yes supabase@3.6.0 projects list
```

El primer `--yes` pertenece a **npx** para resolver el paquete; no se pasa `--yes` a Supabase. No usar `--debug` ni registrar la sesión de login. El token personal se administra con el login de CLI, nunca en Flutter ni en archivos de configuración del proyecto.

Solicitar al titular el **Project Ref** y organización esperados. El nombre por sí solo no identifica un proyecto. Comparar Dashboard y listado: Ref exacto, organización, nombre Ecoquest, región `sa-east-1` / São Paulo y estado operativo. Verificar plan Free en Dashboard; no inferirlo del nombre o región. Si hay más de una coincidencia o cualquier diferencia, detenerse.

Solo tras identificar inequívocamente el destino, preparar el vínculo local (no ejecuta migraciones):

```powershell
$ecoquestRef = Read-Host 'Project Ref verificado de Ecoquest'
if ($ecoquestRef -cnotmatch '^[a-z]{20}$') { throw 'Project Ref inválido' }
npx.cmd --yes supabase@3.6.0 link --project-ref $ecoquestRef --workdir E:\EcoQuest\ecoquest\supabase\deploy\cloud
```

Si la CLI solicita una contraseña, introducirla únicamente en su prompt privado. No usar argumentos con contraseñas ni incluir URLs de base de datos con credenciales en el historial. La vinculación queda en la carpeta `.temp` excluida por `.gitignore`; no se reutiliza el vínculo del entorno local de auditoría.

## 2. Inspección remota previa, exclusivamente lectura

Con sesión disponible e identidad verificada, ejecutar desde el mismo PowerShell (con `$ecoquestRef` conservado):

```powershell
npx.cmd --yes supabase@3.6.0 db query --remote=$ecoquestRef --read-only --file E:\EcoQuest\ecoquest\supabase\deploy\preflight.sql --workdir E:\EcoQuest\ecoquest\supabase\deploy\cloud
```

`preflight.sql` consulta catálogos, RLS, funciones, triggers, buckets, cantidad de usuarios/objetos y existencia del historial, sin recuperar contraseñas, tokens ni registros personales. Si el resultado confirma que existe `supabase_migrations.schema_migrations`, ejecutar:

```powershell
npx.cmd --yes supabase@3.6.0 db query --remote=$ecoquestRef --read-only --file E:\EcoQuest\ecoquest\supabase\deploy\history.sql --workdir E:\EcoQuest\ecoquest\supabase\deploy\cloud
```

Si el historial no existe, registrar ese resultado; no crearlo para inspeccionarlo. Se prefiere esta lectura explícita a comandos que puedan inicializar metadatos. Completar desde Dashboard la lectura de Data API, esquemas expuestos, exposición automática, Auth, SMTP y Storage. Guardar solo evidencia saneada bajo `supabase/deploy/`; cualquier respaldo con datos o credenciales debe permanecer en `private/`, excluido.

**Punto de parada:** presentar inventario real, colisiones, historial y la identidad exacta; pedir autorización antes de continuar con cualquier escritura. Si ya existen objetos `ecoquest`, versiones inesperadas, usuarios reales o buckets, evaluar preservación y compatibilidad. La migración 006 rechaza políticas preexistentes en `storage.objects`; no borrarlas para forzar el despliegue. No utilizar repair/reset ni marcar versiones como aplicadas sin comprobarlas.

## 3. Respaldo y autorización

Antes de la primera escritura, inventariar y respaldar el estado existente: DDL/roles/permisos e historial, datos reales si existen, configuración Auth/API/Storage y los binarios existentes de Storage por separado. Una copia SQL de metadatos no respalda archivos binarios. Verificar que el respaldo sea legible, completo y recuperable; registrar el método y alcance según las herramientas disponibles y el plan Free. No se presume que existan backups automáticos suficientes.

El alcance de autorización debe nombrar Project Ref, organización, siete hashes, etapas, buckets, exposición API, Auth y primer administrador. El primer administrador necesita una identidad real verificada antes de aprobar su promoción. No importar usuarios, contraseñas, solicitudes, saldo, stock ni archivos del stack de pruebas.

## 4. Secuencia posterior a autorización — NO EJECUTADA

Cada comando de escritura exige revalidar el Project Ref y la lista local de archivos antes de ejecutarse. Mantener pausas entre etapas; comprobar código de salida y estado real. La CLI aplicará solo las migraciones pendientes presentes en este workdir. No ejecutar `db push`, `db reset`, `--include-all`, `seed`, `config push` ni copiar carpetas de datos.

### A. Migraciones 001–005

Ya preparadas como copias byte a byte en `cloud/supabase/migrations`:

1. `20261213000100_domain.sql`
2. `20261213000200_integrity_and_auth.sql`
3. `20261213000300_transactional_api.sql`
4. `20261213000400_content_and_photos_api.sql`
5. `20261213000500_rls_and_read_models.sql`

Comando **futuro, solo autorizado**:

```powershell
npx.cmd --yes supabase@3.6.0 migration up --remote=$ecoquestRef --workdir E:\EcoQuest\ecoquest\supabase\deploy\cloud
```

La opción remota se especifica explícitamente; CLI 3.6.0 usa local por defecto. Verificar historial 001–005 antes de crear buckets. Si una etapa falla, detenerse y diagnosticar; no repetir a ciegas ni eliminar versiones.

### B. Tres buckets privados

Mediante Dashboard → Storage (o Storage API con credencial administrativa protegida fuera de Flutter), crear **solo**:

| ID y nombre | Público | Máximo | MIME permitidos |
|---|---|---:|---|
| ecoquest-avatars | No | 5 242 880 bytes | image/jpeg, image/png, image/webp |
| ecoquest-ecopoints | No | 5 242 880 bytes | image/jpeg, image/png, image/webp |
| ecoquest-rewards | No | 5 242 880 bytes | image/jpeg, image/png, image/webp |

Contrato existente: `../storage/buckets.json`. No insertar directamente en `storage.buckets` ni `storage.objects`. Si existen, comparar restricciones y contenido y pedir revisión; no reemplazarlos. Comprobar que el límite global admite 5 MiB. No añadir políticas permisivas temporales. Verificar valores efectivos antes de 006.

### C. Migración 006

Preparación **local**, seguida de una escritura remota únicamente autorizada:

```powershell
node supabase/deploy/stage.mjs 6
npx.cmd --yes supabase@3.6.0 migration up --remote=$ecoquestRef --workdir E:\EcoQuest\ecoquest\supabase\deploy\cloud
```

Verificar versión `20261213000600` y políticas de Storage.

### D. Migración 007

```powershell
node supabase/deploy/stage.mjs 7
npx.cmd --yes supabase@3.6.0 migration up --remote=$ecoquestRef --workdir E:\EcoQuest\ecoquest\supabase\deploy\cloud
```

007 introduce catálogos y contenido educativo/configuración, no identidades, saldos, solicitudes, stock ni fechas de pruebas. No ejecutar ningún otro seed. Confirmar las siete versiones y los datos de referencia.

### E. Data API

En Dashboard → configuración de Data API, añadir `ecoquest` **después** de que exista y estén aplicadas las políticas. Conservar los esquemas necesarios ya existentes; nunca añadir `ecoquest_private`. Mantener deshabilitada la exposición automática de nuevas tablas. No otorgar permisos globales sugeridos por ejemplos genéricos: los grants explícitos ya están en 005. Verificar configuración efectiva y respuesta PostgREST después de actualizar la caché.

## 5. Auth y primer administrador

Preparar email/password con confirmación de correo, URLs de producción y redirecciones exactas aprobadas (sin comodines amplios), límites de envío, protección de registro y SMTP del entorno. No copiar URLs localhost, Mailpit, contraseñas ni límites ampliados del stack de pruebas. Si aún no hay URL de retorno aprobada, mantener pendiente ese ajuste; Flutter todavía no consume Auth remoto.

Crear la cuenta real del responsable mediante un flujo Auth autorizado y confirmar el correo. El trigger provisiona perfil, rol ciudadano y cuenta de puntos. Verificar UUID y correo por un operador. `first_admin.sql` es una plantilla que falla si no se completan ambos datos; exige correo confirmado y se detiene si ya existe otro administrador. Su promoción es una operación de operador transaccional y auditada, separada de las migraciones. No permite autoasignación mediante metadatos del usuario. No contiene contraseñas ni claves.

El acceso administrativo se prueba después con un JWT del usuario, nunca usando service_role como si fuera ciudadano. Las credenciales administrativas de infraestructura permanecen fuera de Flutter.

## 6. Comprobaciones posteriores

Después de autorización y despliegue, ejecutar en lectura el historial, `preflight.sql` y `../review/post_deploy_checks.sql` con `db query --remote=$ecoquestRef --read-only --file ...`. El inventario local de referencia es 31 tablas de dominio, tres privadas, cuatro vistas y 38 funciones; no comparar totales internos de Supabase sin considerar diferencias de versión. Exigir RLS en las 34 tablas propias, políticas/grants esperados y cero filas en las ocho consultas de invariantes.

Verificar desde Dashboard que el esquema privado no está expuesto, los tres buckets son privados y Auth usa las URLs/confirmación/SMTP aprobados. Confirmar que no se importaron usuarios ni movimientos ficticios.

Las pruebas funcionales **remotas** de Auth, REST/RPC, roles y fotos requieren identidades reales aprobadas y autorización para las operaciones que escriban. No ejecutar `audit/integration/run-http.mjs` contra Cloud: está restringido a loopback y genera fixtures. Tampoco cargar el clúster ni los archivos de pruebas. No declarar verificadas las API Cloud por el solo hecho de aprobar consultas SQL. Las pruebas destructivas/de concurrencia con compras o cupos artificiales permanecen en local o en un staging independiente expresamente autorizado.

## Fuentes y archivos

Sintaxis contrastada con `--help` de CLI 3.6.0 y documentación oficial: [CLI v3](https://supabase.com/docs/guides/local-development/cli/migrating-to-v3), [destinos locales y remotos](https://supabase.com/docs/guides/local-development/local-and-hosted-projects), [esquemas personalizados](https://supabase.com/docs/guides/api/using-custom-schemas), [creación de buckets](https://supabase.com/docs/guides/storage/buckets/creating-buckets).

Se crearon únicamente archivos bajo `supabase/deploy`: este plan, consultas de lectura, plantilla de administrador, script de preparación local, manifiesto, exclusiones y workdir con configuración CLI/copias 001–005. Los originales, respaldos y evidencias anteriores se conservan. Flutter, Android y ATARAXIA no se modificaron.
