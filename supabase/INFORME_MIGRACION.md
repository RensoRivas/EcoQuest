# Diseño de migración EcoQuest → Supabase

Fecha: 13 de diciembre de 2026. Proyecto analizado: `E:\EcoQuest\ecoquest`.

> Documento de la fase inicial de diseño. Las afirmaciones de «no ejecutado» siguientes describen esa entrega original. Para la validación posterior en PostgreSQL local, correcciones y pendientes de Supabase, consultar [INFORME_AUDITORIA](audit/INFORME_AUDITORIA.md). No se desplegó nada en el proyecto remoto.

**Alcance realizado:** análisis del código existente, diseño y generación de archivos. No se ejecutaron las migraciones, no se modificó Flutter y no se leyó ni importó el contenido privado del almacenamiento del emulador. Las características del proyecto Supabase se toman de la información proporcionada; no se verificaron mediante acceso remoto. No se inspeccionaron credenciales ni se utilizaron claves privadas.

## 1. Arquitectura y almacenamiento actuales

Se revisaron los 8 archivos de modelos y los 16 archivos de servicios, incluidos los cinco repositorios, `PrototypeSession`, `PreferencesStore`, fuentes de demostración, ubicación, fotografías y compartir. `AppServices` inyecta estos servicios en `AppScope`; los repositorios notifican cambios mediante `ChangeNotifier` y serializan sus escrituras locales. Esa serialización protege una instancia en un proceso, no distintos dispositivos.

| Fuente actual | Contenido y destino |
|---|---|
| `PrototypeSession` / `AppUser` | Identidad, correo, rol, sesión, registro y cambios de contraseña en memoria → Supabase Auth + `profiles` + `user_roles` |
| `ecoquest_profiles_v1` | Mapa de `UserProfile`: usuario, nombre, foto, fecha → `profiles` y `photo_assets` |
| `ecoquest_ecopoints_v1` | Ecopuntos, materiales agrupados, horarios, tarifas informativas, recomendaciones y foto → tablas `ecopoint_*` |
| `ecoquest_favorites_<userId>` | Identificadores favoritos por usuario → `favorites` |
| `ecoquest_recycling_guide_v1` | Educación, cinco categorías, residuos aceptados y advertencias → tablas `guide_*` |
| `ecoquest_collection_v1` | Agenda, solicitudes, secuencia y tarifas → sectores, horarios, solicitudes, actividades y movimientos |
| `ecoquest_points_v1` | Configuración de gamificación, recompensas, canjes y secuencias → gamificación, catálogo, comprobantes y débitos |
| `app_flutter/ecopoint_photos` | Archivos copiados desde galería/cámara; también utilizados por perfil/recompensas → Storage privado + metadatos propios |
| `assets/images/rewards/*` | Fotos iniciales del catálogo, generadas con IA → carga explícita a Storage conservando procedencia |

`EcoPointsMovement`, `EcoPointsSummary`, progreso de nivel y contadores son proyecciones, no saldos independientes que deban importarse. `HomeData` y `HomeDemoData` contienen presentación y valores demostrativos; sus 350 puntos, nombres de ejemplo e impacto estimado **no se convierten en dinero/saldo real ni en actividad acreditada**. Los argumentos de rutas, iconos y selección de pestañas no son entidades persistentes.

`LocationService` obtiene coordenadas, pero no mantiene un historial GPS. `EcopointPhotoService` selecciona y copia archivos; sus rutas absolutas no sirven como URLs remotas. Compartir y mapas OSM no requieren nuevas tablas ni sustituir servicios en esta etapa.

### Reglas detectadas y conservadas

- Guía y recolección usan plástico, papel, cartón, vidrio y metal. Ecopuntos usa plástico, **papel y cartón agrupados**, vidrio, metal y orgánicos. Se separan materiales atómicos y grupos para no perder esa semántica.
- Estados: `pending → confirmed → onTheWay → completed`; desde los tres primeros se puede cancelar con motivo. Completada y cancelada son terminales. No se inventa un estado adicional de rechazo.
- Dirección de solicitud: 5–300 caracteres; se normalizan espacios y se compara sin distinguir mayúsculas. Coordenadas opcionales, siempre en pareja, dentro de rangos geográficos.
- No se repite una solicitud no cancelada del mismo usuario, material, dirección normalizada y fecha, aunque cambie de horario.
- Cupos 0–1000. Toda solicitud no cancelada, incluida la completada, cuenta para la capacidad. Cancelar libera cupo. No se admiten reservas pasadas ni horarios habilitados superpuestos del mismo sector y fecha.
- Fecha, sector y horas de un horario son inmutables; se crea otro horario para cambiarlos. Se permiten cambios futuros de capacidad/activación que respeten las reservas.
- Solo el administrador valida peso, mayor que cero y hasta 10.000 kg, desde el inicio programado y estando en camino. Tarifa 0–10.000 puntos/kg. Se conserva la tarifa aplicada y se redondea el producto a entero; una tarifa cero puede producir una actividad válida con cero puntos.
- Los precios de recompensa son enteros 1–100.000.000; stock 0–1.000.000. El canje exige recompensa activa, precio todavía vigente, stock y saldo. Entregar no vuelve a descontar.
- Configuración de gamificación: tres pasos, umbrales únicos ascendentes, primer nivel en cero y máximo 100.000.000. Las tarifas informativas de ecopuntos no acreditan saldo.
- «Ver como ciudadano» es una vista de presentación: no modifica el rol real ni crea un mecanismo de autorización.

## 2. Esquemas y modelo relacional

Se propone PostgreSQL **15 o superior**, sin PostGIS obligatorio. `btree_gist` permite impedir solapamientos mediante una restricción de exclusión. La versión real y disponibilidad de la extensión se comprobarán en la futura validación.

`ecoquest` contiene 31 tablas de dominio y los endpoints de aplicación. `ecoquest_private` contiene 3 tablas internas y funciones auxiliares. No se reutilizan tablas de ATARAXIA ni se agregan objetos al esquema `public`. La Data API necesita configurar expresamente el esquema de dominio; esa configuración no se realizó. Se conceden permisos mínimos, no los permisos amplios del ejemplo general de documentación. [Esquemas personalizados de Supabase](https://supabase.com/docs/guides/api/using-custom-schemas).

Los atributos, tipos y restricciones exactos están en `001_domain.sql`; este inventario explica sus responsabilidades:

| Tabla de dominio | Atributos principales / relación |
|---|---|
| `profiles` | UUID de Auth como PK/FK; nombre, foto opcional, estado, fechas. Sin contraseña, correo duplicado, rol ni saldo |
| `user_roles` | PK/FK usuario; un rol `citizen` o `admin` |
| `photo_assets` | UUID, bucket, ruta única, autor, MIME, estado pendiente/lista/retirada y fechas |
| `waste_materials` | Seis códigos atómicos, incluido orgánicos |
| `material_groups` | Cinco filtros de ecopuntos, incluido `paper_cardboard` |
| `material_group_members` | Relación N:M grupo–material; papel/cartón son dos miembros de un grupo |
| `collection_materials` | Cinco materiales admitidos, descripción y tarifa actual |
| `collection_recommendations` | Material, posición y recomendación |
| `ecopoints` | UUID, nombre, dirección, latitud/longitud, horario general, descripción, actividad, demostración, revisión y fechas |
| `ecopoint_acceptance` | N:M ecopunto–grupo, tarifa informativa opcional; al menos un grupo por ecopunto |
| `ecopoint_hours` | Ecopunto y día ISO 1–7; texto horario, compatible con «Cerrado» y horarios libres actuales |
| `ecopoint_recommendations` | Ecopunto, posición y texto |
| `ecopoint_photos` | Ecopunto, posición y referencia a foto; el adaptador actual utilizaría la primera |
| `favorites` | PK compuesta usuario–ecopunto; sin favoritos duplicados |
| `guide_education` | Una fila: título, descripción y revisión |
| `guide_categories` | Material, nombre, resumen, descripción y revisión; cinco filas iniciales |
| `guide_accepted_waste` | UUID, material, posición, nombre, descripción y clasificación como PET 1 / PEAD 2 |
| `guide_warnings` | UUID, material, posición y advertencia |
| `collection_sectors` | UUID y nombre único; inicialmente los tres sectores actuales |
| `collection_slots` | UUID, sector, fecha, minutos de inicio/fin, cupos, habilitación; identidad única y exclusión de solapamientos |
| `collection_requests` | UUID, código legible REC, usuario, material, horario, operación idempotente, dirección, coordenadas, estado, motivo y snapshots |
| `collection_status_events` | Historial de estado anterior/nuevo, actor, motivo y fecha |
| `collection_activities` | PK/FK de solicitud validada; peso, tarifa aplicada, puntos calculados, fecha y validador |
| `gamification_settings` | Una fila: motivación, validación y revisión |
| `points_steps` | Tres pasos numerados, título y descripción |
| `gamification_levels` | Nombre y umbral único; nivel calculado desde el acumulado |
| `reward_categories` | UUID y nombre de categoría único |
| `rewards` | UUID, nombre, descripción, categoría, costo, stock, foto, actividad, demostración, revisión y fecha |
| `reward_redemptions` | UUID, código CAN, usuario, recompensa, operación idempotente, puntos descontados, snapshots, entrega y procedencia legacy |
| `point_accounts` | Una fila por usuario utilizada como bloqueo; **no contiene un saldo editable** |
| `point_entries` | Libro inmutable de créditos/débitos, propietario, referencia única de origen, descripción y fecha |

Tablas internas: `import_batches` registra origen estable (`source_id`), hash del export y responsable; `legacy_id_map` relaciona identificadores locales y UUID remotos por origen/entidad, incluso entre lotes posteriores del mismo origen; `role_audit` registra altas/cambios de rol realizados por el operador de base de datos. Los catálogos con código textual usan la traducción de códigos documentada, no un UUID artificial. No tienen permisos para clientes, ni siquiera administradores de la aplicación.

```mermaid
erDiagram
  AUTH_USERS ||--|| PROFILES : identifica
  PROFILES ||--|| USER_ROLES : tiene
  PROFILES ||--|| POINT_ACCOUNTS : posee
  PROFILES ||--o{ COLLECTION_REQUESTS : solicita
  COLLECTION_SECTORS ||--o{ COLLECTION_SLOTS : organiza
  COLLECTION_SLOTS ||--o{ COLLECTION_REQUESTS : reserva
  COLLECTION_REQUESTS ||--o| COLLECTION_ACTIVITIES : valida
  COLLECTION_ACTIVITIES ||--o| POINT_ENTRIES : acredita
  PROFILES ||--o{ REWARD_REDEMPTIONS : canjea
  REWARDS ||--o{ REWARD_REDEMPTIONS : referencia
  REWARD_REDEMPTIONS ||--|| POINT_ENTRIES : debita
  PROFILES ||--o{ FAVORITES : guarda
  ECOPOINTS ||--o{ FAVORITES : recibe
  ECOPOINTS ||--o{ ECOPOINT_ACCEPTANCE : admite
  MATERIAL_GROUPS ||--o{ ECOPOINT_ACCEPTANCE : agrupa
  MATERIAL_GROUPS ||--o{ MATERIAL_GROUP_MEMBERS : contiene
  WASTE_MATERIALS ||--o{ MATERIAL_GROUP_MEMBERS : integra
```

### Normalización y excepciones deliberadas

Las listas/mapas actuales se transforman en relaciones con claves y posiciones; no se almacena todo el estado del usuario en una columna JSON. El JSON de los RPC sirve como entrada transaccional y se descompone en filas.

Los nombres, precio/foto de un canje, tarifa aplicada, fecha/capacidad/habilitación reservadas y nombre de sector son **snapshots históricos intencionales**. No se sincronizan con cambios posteriores de perfil, agenda o catálogo. La fecha copiada también soporta la unicidad diaria de solicitudes. Inicio/fin y sector del horario referenciado son inmutables. Es una desnormalización auditada para conservar el comportamiento del prototipo, no una segunda fuente de saldo.

Los códigos REC/CAN se generan en el servidor y pueden tener saltos; nunca son números consecutivos garantizados. La identidad real es un UUID. Los códigos locales se conservan como `legacy_code` y en el mapeo de procedencia, pues distintos dispositivos pueden tener el mismo REC-000001.

Fechas de eventos: `timestamptz`; calendario y horarios: fecha/minutos con conversión explícita **America/Lima**. La región física São Paulo no cambia la hora de negocio de Cusco.

## 3. Auth y autorización

Integración futura con Supabase Auth para registro, confirmación de correo, login, recuperación/cambio de contraseña y logout. `auth.users.id` es la única FK al esquema administrado de Auth. Un trigger crea perfil, cuenta de puntos vacía y rol ciudadano, ignorando cualquier `role`, `balance`, `status` o foto enviados en metadata. Un nombre inicial se limita a 100 caracteres; después el nombre canónico es el de `profiles`. El correo continúa siendo de Auth. El trigger requiere pruebas antes de activarlo porque un error suyo puede bloquear registros. [Gestión de usuarios](https://supabase.com/docs/guides/auth/managing-user-data).

`user_roles` es la autoridad del rol: no se confía en `raw_user_meta_data`. Las funciones consultan el rol y el estado activo en la base; una etiqueta de interfaz o una copia de rol en Flutter no concede privilegios. Se rechazan sesiones anónimas de Supabase Auth además del rol SQL `anon`.

**Primer administrador y cambios de roles:** únicamente un operador confiable de base de datos, después de verificar el UUID de una cuenta Auth real. No se incluyen contraseñas demo, correo privilegiado preasignado ni un RPC de autopromoción. Los administradores de la aplicación tampoco reciben permisos directos para modificar roles/estado. Esto conserva el alcance actual: no existe un módulo de gestión de identidades. Si se solicita después, requerirá un flujo administrativo específico, no edición libre del perfil.

El estado `suspended` queda previsto para control por operador. El perfil propio puede consultarse para mostrar ese estado, pero los permisos de negocio requieren cuenta activa. Los roles solo se pueden consultar, no editar, desde el cliente.

La referencia de perfil a Auth utiliza `ON DELETE RESTRICT`: impide borrar accidentalmente identidades vinculadas al historial. No se implementa aquí un proceso de eliminación/anonimización de cuenta; debe definirse antes de ofrecerlo en producto.

### Matriz de acceso efectivo

Ambos roles de aplicación usan el rol SQL `authenticated`; se distinguen mediante políticas y comprobaciones de servidor. `anon` no accede al dominio. Los permisos de tablas y RLS se requieren simultáneamente; las vistas usan `security_invoker=true` para no eludir las políticas. [RLS de Supabase](https://supabase.com/docs/guides/database/postgres/row-level-security).

| Operación | Ciudadano | Administrador de aplicación |
|---|---|---|
| Leer ecopuntos/guía/configuración/agenda | Sí, con sesión activa | Sí |
| Crear/editar ecopuntos, educación, categorías y gamificación | No | RPC administrativos; revisiones para evitar sobrescrituras |
| Eliminar ecopunto | No | Sí; favoritos/relaciones se eliminan por FK, no archivos ni movimientos |
| Consultar catálogo | Solo activo | Incluye inactivo |
| Editar stock/costo/fotos de recompensa | No | RPC con revisión esperada |
| Ver perfil/rol | Solo propio | Propio y lectura de ciudadanos |
| Editar perfil | Solo nombre/foto propios | Solo nombre/foto propios |
| Editar rol/estado de cuenta | No | No; operador confiable fuera de Flutter |
| Favoritos | Solo propios | Solo propios |
| Crear solicitud | Solo propia; propietario y estado los fija el servidor | Solicitud propia usando la misma operación |
| Consultar solicitudes/actividades/canjes/movimientos | Solo propios | Todos; filtrar por propio en «Ver como ciudadano» |
| Confirmar, poner en camino, cancelar o validar peso | No | RPC administrativo |
| Canjear | Cuenta propia; servidor verifica saldo/precio/stock | Cuenta propia, sin descuento arbitrario |
| Confirmar entrega | No | RPC administrativo idempotente |
| Escribir saldo, créditos, débitos, comprobantes o actividades directamente | No | No; exclusivamente funciones revisadas o importación confiable |

Las funciones `SECURITY DEFINER` tienen `search_path=''`, referencias calificadas, autorización interna y EXECUTE revocado inicialmente a PUBLIC/anon/authenticated/service_role. Se habilitan explícitamente solo 15 RPC y los auxiliares mínimos necesarios para RLS. El esquema interno no se expone en Data API. No se conceden permisos automáticos a futuras tablas/funciones. [Funciones de base de datos](https://supabase.com/docs/guides/database/functions).

No hay claves privadas en los archivos generados. En una futura app solo se usarían URL y clave publicable, junto con la sesión Auth del usuario; nunca `service_role`, claves secretas o contraseña PostgreSQL. Un importador privilegiado se ejecutaría en un entorno confiable independiente, no dentro del APK.

## 4. Transacciones, concurrencia y lectura

| RPC | Responsabilidad |
|---|---|
| `request_collection` | UID del JWT, horario bloqueado, capacidad global, duplicado diario y clave de operación por usuario |
| `admin_change_collection_status` | Transiciones permitidas y motivo de cancelación; cancelación libera capacidad |
| `complete_collection` | Estado + peso + tarifa vigente + actividad + crédito en una transacción; reintento con mismo peso devuelve la validación sin repetirla |
| `redeem_reward` | Bloquea cuenta y recompensa; verifica precio, saldo y stock; crea recibo/débito y descuenta stock conjuntamente |
| `admin_confirm_reward_delivery` | Marca entrega una vez, sin nuevo débito |
| `admin_save_reward`, `admin_save_slot` | Revisión de catálogo y reglas de agenda/cupos/solapamientos |
| `collection_availability` | Conteos de todas las reservas, devolviendo solo agregados; evita contar únicamente las solicitudes visibles por RLS al ciudadano |
| `admin_save_ecopoint` | Guarda padre, materiales, horarios, recomendaciones y foto conjuntamente |
| `admin_save_guide_education`, `admin_save_guide_category`, `admin_save_gamification` | Edición atómica con revisión esperada; las listas pueden agregar/editar/eliminar entradas |
| `prepare_photo`, `finalize_photo`, `retire_photo` | Reserva, confirmación y retiro seguro de metadatos de archivo |

El cliente genera una operación estable para cada intención y la reutiliza al reintentar. Un UUID aleatorio como texto sirve para `operation_id`. La unicidad es `(user_id, operation_id)`; reutilizarla con otro payload se rechaza. Para una nueva solicitud tras cancelar se genera otra operación. Reintentar no fuerza nuevamente stock/capacidad actuales si ya existe un resultado confirmado.

Orden de bloqueos: horario → solicitud → cuenta para recolecciones; cuenta → recompensa para canjes. La capacidad se cuenta bajo bloqueo del horario y los débitos bajo bloqueo de cuenta. UNIQUE impide duplicar el origen de cada crédito/débito; CHECK evita stock/pesos/tarifas inválidos. Triggers diferidos exigen que solicitud completada, actividad y crédito, o recibo y débito, existan juntos al finalizar la transacción. El libro no permite UPDATE/DELETE. No hay un RPC público para créditos legacy o ajustes arbitrarios.

`btree_gist` y la exclusión de intervalos protegen solapamientos incluso con dos administradores concurrentes. Una revisión obsoleta de recompensa no puede restaurar stock vendido. La migración no depende de una cola Dart ni de un saldo enviado por el dispositivo. Ante timeout HTTP se consulta/reintenta la misma operación; no se presume fallo ni se inventa un segundo canje. [Bloqueos PostgreSQL](https://www.postgresql.org/docs/current/explicit-locking.html).

Cuatro vistas proporcionan lecturas compatibles: `collection_request_details`, `points_summary`, `points_movement_history` y `activity_history`. La última incluye pendientes/canceladas con cero puntos **sin insertarlas en el libro financiero**. Saldo disponible = suma de movimientos; acumulado histórico = créditos; canjeados = débitos. Nivel/progreso se calculan por umbral. La consulta de saldo no suma una página parcial del historial REST. El adaptador futuro deberá paginar el historial completo y aplicar filtros/orden en servidor.

## 5. Fotografías en Storage

Configuración propuesta: `storage/buckets.json`, tres buckets privados de 5 MiB por archivo, JPEG/PNG/WebP. Se crearán después mediante API/Dashboard, no escribiendo `storage.objects`/`storage.buckets` mediante SQL. La migración 006 comprueba esa configuración. Storage conserva el archivo real; `photo_assets` es metadata propia de EcoQuest. [Diseño del esquema Storage](https://supabase.com/docs/guides/storage/schema/design).

1. `prepare_photo` reserva un UUID y ruta `<auth.uid>/<foto_uuid>.<ext>`; solo administradores reservan fotos de ecopuntos/recompensas. Máximo propuesto: 20 cargas pendientes por usuario.
2. Storage API carga a esa ruta con `upsert=false`. RLS exige una reserva pendiente del mismo autor.
3. `finalize_photo` comprueba que exista el objeto con el MIME esperado y marca lista la foto.
4. Se referencia en perfil, ecopunto o recompensa. El trigger exige estado listo, bucket correcto y propietario correcto en avatares.
5. Para retirar una foto, primero se quitan sus referencias permitidas. `retire_photo` bloquea la fila y rechaza referencias actuales o históricas; después Storage API puede borrar el objeto. No se borran imágenes utilizadas por recibos.

No se concede UPDATE sobre objetos: una imagen nueva recibe una ruta nueva, evitando alterar fotos de comprobantes anteriores. Los bloqueos de referencia/retiro evitan adjuntar una foto ya retirada. Una carga y PostgreSQL no forman una transacción distribuida; las filas pendientes/retiradas permiten reanudar o limpiar con un proceso confiable posterior, sin fingir atomicidad entre ambos sistemas.

Lectura: avatar propio o administrador; fotos de ecopuntos referenciadas; fotos de recompensas activas y las necesarias para el historial propio; además el autor y el administrador pueden revisar sus cargas. Un ciudadano no lista/lee avatares ajenos ni borradores de otro usuario. Una foto desactivada puede seguir disponible para un canje histórico.

Se utilizarán descargas autenticadas o URLs firmadas de vida corta —propuesta: 5 minutos—, no URLs públicas permanentes. La firma ya emitida sigue válida hasta expirar; cambiar una política no la revoca inmediatamente. No se guardan esas URLs temporales en las tablas. [Control de acceso Storage](https://supabase.com/docs/guides/storage/security/access-control).

MIME y tamaño no sustituyen comprobar/decodificar contenido real ni eliminar EXIF sensible. La futura carga/importación debe verificar el tipo por contenido, procesar imágenes según la política acordada y gestionar cuotas, pendientes y archivos huérfanos. El SQL no implementa un antivirus ni un procesador de imágenes.

## 6. Migración local propuesta, sin ejecución

### A. Congelar y respaldar

Respaldar preferencias, fotos y assets por instalación, registrar versión, origen y hashes. No desinstalar, borrar claves ni sobrescribir el respaldo. Definir una ventana sin nuevas escrituras financieras para el corte; un respaldo antiguo no captura operaciones posteriores. Esta etapa no copió ni alteró los datos personales locales.

Excluir explícitamente datos `ecoquest_qa_*`, fixtures y cuentas de demostración del conjunto real. Un registro local no prueba una actividad real: los datos del prototipo requieren revisión de procedencia antes de acreditarlos en el servicio compartido.

### B. Resolver identidades

Crear/verificar las cuentas reales mediante Auth y construir `(origen, local_user_id) → auth_uuid`, aprobado por un responsable. No unir dispositivos por nombre ni asumir que `demo-alex`/`demo-admin` representan a la misma persona. No crear automáticamente administradores por un email de ejemplo. Las contraseñas/altas de sesión son volátiles y no se migran; los usuarios deberán registrarse o recibir una invitación/recuperación real controlada.

### C. Extraer y validar

Leer JSON sin modificarlo y comprobar versiones, campos, duplicados, rangos y referencias. Resolver archivos faltantes sin reemplazar silenciosamente fotos del usuario. Validar cada imagen, copiarla a Storage por API y conservar un mapeo entre ruta local y UUID remoto.

Traducir `RecyclingMaterial.paper` de ecopuntos a `paper_cardboard`; no duplicar su tarifa informativa en dos tarifas financieras. Guía/recolección `paper` y `cardboard` mantienen su identidad. Reconciliar configurable local con defaults en vez de reemplazar ediciones por las semillas.

Los timestamps sin zona de recolección/canje representan hora de Lima en el código actual; interpretarlos como UTC desplazaría cinco horas. Respetar `Z`/offset cuando existan y documentar la zona del origen para otros campos ambiguos.

### D. Importar por dependencias con procedencia

1. Lote revisado y mapa de usuarios Auth; perfiles/cuentas/roles ciudadanos existentes.
2. Catálogos/configuraciones revisados, fotos mediante el ciclo de Storage y mapeos.
3. Ecopuntos, aceptaciones, horarios, recomendaciones y asociaciones de fotos en una transacción por agregado.
4. Agenda y solicitudes con sus snapshots originales, códigos legacy y estado real.
5. Actividades validadas y sus créditos **una sola vez**, junto con las solicitudes completadas en la misma transacción. El importador no utiliza el RPC de alta normal para reconstruir estados históricos.
6. Catálogo con **stock actual guardado**, recibos existentes y débitos correspondientes. No descontar otra vez el stock al importar recibos: el prototipo ya lo descontó.
7. Favoritos propios con referencias resueltas, sin duplicación.

El importador privilegiado no se implementó ni se ejecutó. Usaría una conexión de operador o un procedimiento restringido revisado; estas migraciones no conceden DML global a `service_role` en las tablas nuevas. No usar el cliente Flutter para importar saldos. Mantener el mismo `source_id` en sucesivos exports de una instalación lógica: la unicidad del hash por origen detecta un lote idéntico y la PK de `legacy_id_map` conserva el UUID de cada registro entre lotes. El importador deberá verificar también equivalencia de datos, commit del lote y reanudación; no se promete deduplicación entre copias de dispositivos diferentes sin reconciliación. Si se determina que dos respaldos son copias del mismo origen, deben compartir el origen canónico aprobado; no crear otro origen para volver a importar sus créditos.

No hay que importar `EcoPointsMovement` además de las solicitudes y canjes: duplicaría acreditaciones/débitos. No tomar el saldo visual como fuente. Una solicitud completada debe conservar peso, tarifa y puntos calculados consistentes. Revisar diferencias de aritmética double/decimal antes de aprobar; no alterar puntos históricos para hacerlos coincidir sin dejar constancia.

Los registros antiguos pueden no tener `rewardId`, `operationId`, tarifa explícita o actor de validación/entrega. Se admiten recibos/actividades marcados legacy y validador/entregador desconocido cuando corresponda; no se inventa un administrador. El código actual aplica una tarifa de respaldo si falta `validatedRate`: su uso deberá marcarse y revisarse. Recibos sin recompensa no rebajan stock actual por inferencia. Créditos/débitos legacy sin vínculo se reservan para evidencia revisada excepcional, no para convertir valores demo en saldo.

Solicitudes huérfanas, cupos excedidos, estados imposibles, historial negativo o datos no verificables se ponen en un informe de incidencias del importador y permanecen en el respaldo. **No se corrigen creando puntos, perdiendo movimientos o descartando datos silenciosamente.** Una cuenta sin correspondencia Auth bloquea la importación de sus operaciones hasta resolverla.

### E. Reconciliar y activar

Comparar por usuario: créditos históricos, débitos, disponible, actividades/peso y canjes. Comparar por recompensa: stock actual, precio y recibos; por horario: capacidad/reservas; y referencias/fotos, guía, favoritos y permisos. Validar hashes de archivos y que las fotos listas existan realmente.

Después de pruebas aisladas y aprobación, seleccionar Supabase como fuente autoritativa. Conservar los respaldos locales en modo de archivo; no ejecutar una sincronización bidireccional ciega. Si ya existen operaciones remotas nuevas, un rollback de la UI no puede volver a acreditar desde una copia local antigua: requiere conciliación, no simplemente desactivar una bandera.

## 7. Integración Flutter posterior, aún no realizada

No basta con sustituir `PreferencesStore`: los repositorios actuales guardan agregados completos y dependen directamente de `PrototypeSession`. Se propone una interfaz de sesión, DTO remotos y adaptadores de repositorio inyectados en `AppServices`, manteniendo sus operaciones funcionales. Hará falta adaptar IDs UUID/códigos legibles y separar referencia de Storage de ruta de archivo local. No se agregaron interfaces, paquetes ni cambios a las pantallas ahora.

Preservar los componentes visuales: un adaptador de fotografías puede descargar/cachear imágenes autenticadas para mantener el comportamiento de archivos local. El nombre/correo/rol se construyen desde Auth y perfil; no se sigue utilizando el nombre demo de `HomeData`. El cambio de contraseña pasa a Auth, con verificación/reauthenticación conforme a su configuración. En la futura fase se configurarán confirmación de correo, redirecciones y recuperación; no se modificó Android para ello.

Sin conexión: cachear contenido educativo/materiales y lecturas por usuario; conservar borradores de dirección/horario. No confirmar reservas, acreditar puntos o descontar saldo/stock de forma autoritativa offline. Al recuperar red se envía la misma operación idempotente y se revisa capacidad/precio actual. No mezclar cachés de cuentas al cambiar sesión. El detalle de cola, resolución de conflictos, protección de tokens y borrado de caché por usuario pertenece a la implementación posterior.

Para editores con revisiones, un conflicto obliga a recargar/combinar la sección editada, nunca a reenviar silenciosamente un documento viejo sobre otro administrador. Después de cada operación financiera se refrescan inicio, perfil, saldo e historial desde la misma proyección del servidor. Realtime no es necesario para la primera integración y no se habilitó una publicación.

## 8. Validación realizada y pasos pendientes

Se efectuó revisión estática de archivos, referencias y privilegios, y comparación SHA-256 de los 108 archivos de Flutter/configuración/Android incluidos en el manifiesto de revisión. El resultado se guarda en `review/static_review.json`. Esto **no compila SQL ni prueba RLS, bloqueos o Auth contra PostgreSQL**.

No se ejecutaron SQL, tests de Supabase, importación, llamadas al proyecto remoto, `db push`, `db reset`, cambios de Dashboard ni pruebas Flutter/build, porque el código Flutter permanece intacto y esta fase solo prepara el diseño. El APK existente no se regeneró ni reemplazó.

Antes de aplicar: revisar las 7 migraciones, versión PostgreSQL, extensión y propietarios, esquemas expuestos, políticas previas, ciclo de fotos y decisiones legacy. Validar en Supabase local con CLI/Docker o un entorno aislado autorizado, sin depender de funcionalidades de pago del plan Free. Crear buckets por API antes de 006; no retirar su preflight ni borrar políticas ajenas para forzar la ejecución. No exponer `ecoquest_private` ni habilitar privilegios automáticos.

El [plan de aceptación](review/acceptance_plan.md) incluye pruebas de ciudadanos distintos, administrador y sesión ausente, ataques de metadata, DML directo, concurrencia, rollback, idempotencia, snapshots, fotos y migración. `review/post_deploy_checks.sql` contiene únicamente consultas posteriores propuestas; ninguna fue ejecutada. No se declara aprobada ninguna prueba de base de datos en esta entrega.
