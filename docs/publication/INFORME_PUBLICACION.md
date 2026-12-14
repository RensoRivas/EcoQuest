# Auditoría para publicación pública de EcoQuest

> Actualización del primer commit autorizado: el banner de Pinterest se conserva en privado y fue reemplazado por una ilustración geométrica original de igual tamaño. El estado actual se documenta en [PRECOMMIT_REPORT.md](PRECOMMIT_REPORT.md) y [RELEASE_VERIFICATION.md](RELEASE_VERIFICATION.md). Este informe conserva los resultados históricos; la clonación descrita abajo utilizó el banner anterior. El proyecto se mantiene sin licencia explícita por decisión del titular.

Fecha: 13 de diciembre de 2026, America/Lima. Trabajo exclusivo en `E:\EcoQuest\ecoquest`.

**Resultado: preparado técnicamente para revisar el primer commit público, sin publicar todavía.** La exportación limpia pudo clonarse, configurar dependencias, analizarse, ejecutar 202 pruebas y compilar Android. Quedan decisiones de publicación y limitaciones descritas abajo.

## Hallazgos ya comprobados

No existe `.git` en el proyecto entregado ni un historial Git local accesible. El titular confirmó expresamente que este será el primer repositorio. La revisión histórica queda como **no aplica: no existen commits previos disponibles**, no como un escaneo aprobado de un historial inexistente. Evidencia: [HISTORY_REVIEW.json](HISTORY_REVIEW.json).

El escaneo inicial detectó 19 coincidencias; al ampliarlo a asignaciones y secretos de firma se identificaron **21 coincidencias**, no 21 credenciales únicas, en cinco archivos de `supabase/audit/integration/private/`. Incluyen contraseñas de cuentas de prueba locales, tokens de sesión, clave secreta local, JWT service_role, secreto JWT y cadenas de conexión con contraseña del entorno Docker local. Se preservan excluidas; no se reproducen sus valores ni se prueban contra servicios remotos.

**Cero secretos reconocidos entre los archivos candidatos a publicación** tras aplicar las exclusiones. Se analizaron 478 archivos de texto/entradas de archivo y el contenido del ZIP de Supabase, antes de esta última actualización documental; el resultado final actualizado está en [AUDIT_RESULTS.json](AUDIT_RESULTS.json). No se encontraron coincidencias con los formatos de claves Brevo API/SMTP revisados. La ausencia de coincidencias no certifica formatos desconocidos ni secretos guardados fuera del proyecto.

Las claves publicables de Supabase y los JWT anon se clasifican aparte: no son contraseñas de administrador. La clave publicable en AuthConfig no se retiró ni se cambió el backend porque no es secreta y la tarea no autoriza modificar el comportamiento de la aplicación. Tampoco se utilizó una credencial privada para hacer funcionar el clon. Referencia: [tipos de claves Supabase](https://supabase.com/docs/guides/getting-started/api-keys).

Una contraseña deliberadamente incorrecta del caso negativo de Auth local fue revisada como fixture, no como una credencial de producción. Las cuentas ficticias de test/support no se habilitan en la aplicación de producción.

## Riesgos encontrados y tratamiento

| Riesgo | Tratamiento |
|---|---|
| Credenciales de pruebas en archivos privados | Exclusión global de private/ y comprobación Git de candidatos; datos conservados |
| Clústeres PostgreSQL con contraseñas/archivos de datos | Fuera de publicación; no se eliminan ni se recorren sus binarios |
| Respaldo del emulador de aproximadamente 126 MB | Archivo tar excluido; su contenido no fue inspeccionado y puede contener datos personales |
| Dumps XML de preferencias, galería y ventanas de Android | QA usa una lista de inclusión para informes/scripts/resúmenes; capturas crudas quedan locales |
| ZIP de Supabase | Revisado en memoria y excluido por duplicación/posible desactualización; no sustituye migraciones canónicas |
| APK y cachés con datos específicos de la máquina | Excluidos; regenerados correctamente en el clon |
| README desactualizado con login simulado | Reescrito con estado actual, arquitectura y límites reales |
| Documentación antigua de Supabase | Se conservó con una nota que distingue su estado histórico del despliegue actual |
| URL fija del backend del titular | Documentada como límite; otro desarrollador debe cambiarla para su propio Supabase |
| Ausencia de licencia/autoría confirmada y procedencia incompleta de imágenes | Pendiente de decisión del titular antes de publicar |

Las exclusiones evitan la inclusión normal en un primer commit; no son una barrera frente a git add -f, cargas manuales de archivos o un ZIP completo de la carpeta. No publicar una copia completa del workspace ni sus repositorios sintéticos de auditoría.

## Cambios realizados

- `.gitignore`: entorno/configuración privada, tokens locales, estado CLI, clusters, dependencias Node, cachés, material de firma, compilaciones, archivos comprimidos y respaldos. Copias de despliegue generadas quedan fuera, pero **supabase/migrations conserva las siete migraciones originales**.
- QA conserva informes técnicos, scripts y resúmenes seleccionados, sin preferencias, capturas ni respaldos de dispositivo. Los logs crudos y algunos snapshots de configuración no se publican; los documentos que los referencian se conservan como registro histórico.
- `.env.example`: solo parámetros públicos admitidos; explica que Flutter no carga .env automáticamente. Nunca contiene credenciales DB, service_role ni SMTP.
- `README.md`: tecnologías y versiones reales, arquitectura, módulos, límites local/Cloud, instalación, configuración, pruebas, fuentes y licencias pendientes.
- `SECURITY.md`: separación de claves publicables/secretas, protección de enlaces, límites del prototipo y tratamiento de una exposición.
- `supabase/README.md`: nota de estado actualizado, sin eliminar su texto histórico.
- `docs/publication/CONFIGURACION_PUBLICA.md`, este informe, evidencias y scripts de auditoría/exportación/recopilación.

No se modificaron archivos funcionales de Flutter, tests, Android, Gradle, NDK ni migraciones. No se cambió diseño ni lógica de negocio, ni se consultaron/modificaron servicios Cloud del proyecto. No se publicaron repositorios ni archivos en GitHub. El README previo se conserva localmente en `.publication-work`.

## Prueba real de exportación y clonación local

Para comprobar exactamente las reglas de Git se inicializó un repositorio **temporal y aislado** bajo `.publication-work`, se calculó la lista de archivos no ignorados y se construyó un commit sintético local con esos candidatos. Se hizo un git clone local sin hardlinks. No es el historial original ni un commit del repositorio principal; no tiene ningún push ni publicación.

La exportación final omite archivos privados, bases locales, preferencias, caches y compilaciones. Sus dependencias y artefactos se generaron desde cero en esa carpeta; no se copiaron node_modules, build, .dart_tool ni local.properties. Este último fue regenerado por Flutter para el SDK de la máquina.

| Control en el clon limpio | Resultado |
|---|---|
| flutter pub get --enforce-lockfile | Aprobado |
| flutter analyze --no-pub | Aprobado, sin observaciones |
| flutter test --no-pub | **202 aprobadas, 0 fallidas, 0 omitidas** |
| flutter build apk --debug --no-pub --dart-define-from-file=.env | Aprobado |
| Archivos de código/pruebas/configuración comparados con original | 127 idénticos |
| Migraciones canónicas originales y clonadas | 7 hashes intactos |
| Enlaces locales del README | 10 destinos comprobados |
| Secretos reconocidos entre candidatos Git | 0 |

El .env del clon provino del ejemplo con un marcador de clave pública; se verificó que Flutter acepta esa configuración al compilar. **No se ejecutó la aplicación con esa clave ficticia ni se declaró un login funcional.** La configuración de un backend distinto requiere la modificación manual de URL documentada; no se implementó SUPABASE_URL por ocultación ni se fingió que la variable existe.

El compilador emitió avisos de dependencias sobre source/target Java 8 y API de geolocator obsoleta; el build terminó correctamente. No se alteró Gradle/NDK para ocultarlos.

Resumen publicable: [CLONE_RESULTS.json](CLONE_RESULTS.json). Los registros completos de ejecución se conservaron localmente bajo docs/publication/evidence y no se publican como si fueran datos fuente.

## Limitaciones de seguridad y publicación

- El escaneo es por patrones y contexto, no una garantía matemática ni un análisis de binarios. Se excluyeron cachés/dependencias/clústeres; imágenes no se sometieron a OCR. El tar grande del emulador no se abrió y permanece excluido.
- No se inspeccionó el gestor de credenciales del sistema, archivos de otra máquina ni repositorios remotos. No hubo historial real para revisar, conforme a lo confirmado por el titular.
- Los reportes históricos contienen rutas locales, identificadores técnicos del proyecto y referencias a evidencia privada. No son claves secretas, pero el titular debe aceptar su publicación o preparar resúmenes adicionales si desea reducir metadatos personales.
- La clave publicable no requiere rotación por aparecer en un cliente; el backend debe mantener RLS, políticas de registro y límites adecuados. Antes de una demo abierta, revisar cuotas SMTP/registro y preferir un proyecto dedicado. No se cambiaron esas configuraciones en esta auditoría.
- La entrega académica todavía no tiene cerrada la aceptación Auth real en Android; el resto del negocio sigue local. El README lo declara, sin prometer una operación municipal ni una sincronización inexistentes.

## Antes de publicar

1. Completar autoría, contacto y licencia del código; confirmar derechos del banner y demás recursos. La procedencia de imágenes de recompensas ya está registrada, sin que eso sustituya la revisión del titular.
2. Decidir el backend autorizado para la demo y revisar su exposición pública/registro/SMTP. No compartir claves secretas ni datos reales para facilitar la evaluación.
3. Inicializar el repositorio principal cuando corresponda y revisar el contenido staged; comprobar que siguen fuera private/, respaldos y cachés. Las exclusiones no sustituyen esa revisión.
4. Ejecutar un escáner independiente sobre los archivos staged y activar las protecciones de secretos disponibles en GitHub. Si alguna credencial privada se hubiera compartido por otro canal, revocarla/rotarla antes de publicar; no se encontró evidencia de eso en esta carpeta.
5. Reemplazar el marcador URL_DEL_REPOSITORIO del README cuando se cree el destino real. Revisar enlaces históricos y decidir qué metadatos de máquina/identificadores del backend se desean conservar públicamente.

**No se ha publicado nada.** La preparación técnica y la reproducibilidad del código están comprobadas; la aprobación final de autoría, licencia, recursos y destino corresponde al titular.
