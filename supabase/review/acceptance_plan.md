# Plan de aceptación previo a aplicar la migración

**Plan original de diseño, no informe de ejecución.** La auditoría posterior ejecutó 65 casos SQL y mantiene seis escenarios de integración Supabase pendientes; consultar [resultados actuales](../audit/INFORME_AUDITORIA.md) e [inventario ejecutado](../audit/test_results.json). Los escenarios de este plan no se corresponden uno a uno con ese inventario. La revisión estática tampoco sustituye las pruebas reales.

Preparar un entorno aislado autorizado con PostgreSQL/Supabase compatibles, dos ciudadanos A/B, administrador y cuenta suspendida. Crear las identidades mediante Auth y asignar el administrador solo desde una conexión de operador. No usar las contraseñas demo como credenciales reales ni ejecutar estas pruebas sobre los datos existentes.

Las pruebas de RLS deben utilizar JWT reales de cada usuario o un arnés equivalente con roles/JWT correctamente configurados. Consultas ejecutadas como propietario de la base no demuestran aislamiento. Para concurrencia, usar conexiones independientes con una barrera simultánea, no dos llamadas secuenciales.

| Caso | Comprobación y resultado esperado |
|---|---|
| A01 | Registro con metadata `role=admin`, saldo y estado falsos: queda ciudadano, activo y cuenta sin movimientos; los campos privilegiados se ignoran |
| A02 | Registro normal y usuario Auth previo a la migración: perfil/cuenta/rol ciudadano existen una vez; fallo deliberado del trigger revierte el alta sin datos parciales |
| A03 | Sin JWT y con JWT de Auth anónimo: no hay acceso a tablas ni RPC de negocio |
| A04 | Ciudadano A no consulta perfiles, solicitudes, recibos, movimientos ni favoritos de B |
| A05 | PATCH/UPSERT del rol, estado, ID o saldo por ciudadano o administrador de app: denegado; nombre/foto propios sí se actualizan |
| A06 | Quitar rol administrador desde operador: nuevas operaciones administrativas se rechazan aunque el cliente conserve una etiqueta/JWT viejo |
| A07 | Cuenta suspendida: puede conocer su perfil/estado y cerrar sesión, pero no operar sobre negocio ni Storage |
| A08 | Manipular `p_user_id`, propietario o `citizenPreview`: no altera la autorización ni permite usar la cuenta de otro usuario |
| E01 | Alta/edición de ecopunto con materiales, horarios y recomendaciones: commit conjunto; error en un hijo revierte también el padre |
| E02 | Ecopunto sin materiales, coordenadas no finitas/fuera de rango o día ISO inválido: rechazado |
| E03 | Dos ediciones concurrentes de la misma revisión: una obliga a recargar; editar secciones distintas requiere combinar sobre la revisión actual |
| E04 | Eliminar ecopunto como administrador: elimina relaciones/favoritos pertinentes; no elimina imágenes por SQL ni historial financiero |
| E05 | Añadir dos veces favorito y repetir DELETE: estado final idempotente, sin filas duplicadas ni cambios en favoritos ajenos |
| G01 | Cambiar educación, residuos y advertencias con revisión correcta: ciudadano ve contenido actualizado; no aparecen categorías adicionales ni orgánicos en la guía |
| G02 | Documento inválido, texto vacío, lista con tipos incorrectos o revisión vieja: error y conservación de todo el documento anterior |
| G03 | Gamificación con menos de tres pasos, sin umbral cero o con umbral duplicado: rollback; consultas ordenan umbrales ascendentemente |
| C01 | Reserva válida: propietario del JWT, estado pendiente, snapshots correctos y códigos únicos generados por servidor |
| C02 | Dirección equivalente por mayúsculas/espacios, mismo usuario/material/día y otro horario: no duplica; otro usuario sí puede reservar si hay cupo |
| C03 | Dos conexiones reservan la última plaza: exactamente una nueva reserva; la otra obtiene agotado y no deja datos parciales |
| C04 | Dos conexiones crean intervalos habilitados superpuestos del mismo sector/día: una falla por exclusión; límites contiguos sí se permiten |
| C05 | Horario pasado, deshabilitado o capacidad cero: no se reserva; bajar capacidad por debajo de reservas es rechazado |
| C06 | Consultar disponibilidad como A cuenta reservas de B sin revelar nombres/direcciones; no resta únicamente las filas visibles por RLS |
| C07 | Reintento con misma operación/payload retorna la misma solicitud; otro payload con la misma operación se rechaza |
| C08 | Cancelar con motivo libera plaza; motivo vacío y transiciones inválidas se rechazan; completada/cancelada no regresan a otros estados |
| P01 | Ciudadano intenta confirmar, poner en camino, completar o insertar créditos/débitos directamente: denegado |
| P02 | Administrador valida antes del horario o con peso 0, NaN, infinito o >10.000: no cambia estado ni puntos |
| P03 | Dos validaciones/reintentos de la misma solicitud/peso: una sola actividad y un solo crédito; otro peso se rechaza |
| P04 | Tarifa cero: actividad completada válida y crédito de cero, sin saldo ficticio |
| P05 | Cambiar tarifa después de validar no altera crédito histórico, peso, tasa aplicada ni nivel histórico |
| P06 | Error simulado al insertar crédito/débito: revierte estado o recibo, saldo y stock; no queda un agregado parcialmente confirmado |
| R01 | Recompensa agotada, inactiva, costo cambiado o saldo insuficiente: no hay recibo, débito ni reducción de stock |
| R02 | Dos canjes concurrentes con saldo para uno: solo uno procede; con última unidad compartida entre A/B, solo uno obtiene la unidad |
| R03 | Misma operación/payload incluso tras cambio de precio: retorna comprobante anterior sin nuevo descuento; payload diferente es rechazado |
| R04 | Editor abierto antes de un canje intenta guardar stock viejo con revisión vieja: rechazado |
| R05 | Repetir confirmación de entrega: misma fecha/actor conservados, sin nuevo débito ni cambio de stock |
| H01 | Saldo inicio/perfil/EcoPuntos coincide con la proyección; acumulado no baja al canjear; historial incluye pendientes/canceladas con cero sin contaminar el libro |
| H02 | Historial con más filas que el límite REST: paginación completa y saldo agregado correcto; filtros/orden no cruzan propietarios |
| S01 | Ciudadano reserva/carga avatar propio; no sube catálogo ni ruta ajena; carga sin reserva o con MIME/tamaño inválido es rechazada |
| S02 | Foto pendiente/no existente/de bucket incorrecto/retirada o avatar de B: no se adjunta; finalize posterior a carga correcta es idempotente |
| S03 | Leer avatar ajeno o borrador de otro usuario: denegado; catálogo referenciado e imagen de un canje propio inactivo: permitido |
| S04 | Sobrescribir/mover sobre archivo existente o eliminar foto en uso: denegado; retirar foto huérfana y borrar por Storage API sí funciona |
| S05 | Carrera adjuntar/retirar: no termina con una referencia nueva a una foto retirada; caída entre reserva/carga/finalización es recuperable |
| S06 | Buckets siguen privados; URL pública no funciona; URLs firmadas expiran, sin prometer revocación inmediata antes de su vencimiento |
| M01 | Importar copia con IDs iguales de otro origen: se exige reconciliación; repetir lote aprobado no duplica usuarios, solicitudes, créditos ni canjes |
| M02 | Importar catálogo ya descontado: stock queda igual al snapshot, sin volver a restar canjes históricos |
| M03 | Histórico completado sin validador conocido/recibo sin recompensa: se preserva con procedencia legacy y relaciones financieras consistentes, sin inventar actor |
| M04 | Datos inválidos, saldo negativo, fecha ambigua, imágenes faltantes o propietario no resuelto: incidencia revisable, conservación del respaldo, sin crédito inventado |
| M05 | Tiempo naive Lima se convierte al instante UTC correcto; agenda/códigos/snapshots no cambian por región São Paulo ni por horario del dispositivo |
| I01 | Integración Flutter futura: cambio de cuenta aísla cachés; guía offline disponible; no se confirma reserva/canje offline; reintento tras timeout usa la misma operación |

Además, ejecutar las consultas de `post_deploy_checks.sql` como revisión de integridad y permisos. Esas consultas no validan por sí solas los accesos con JWT, el almacenamiento binario ni los escenarios concurrentes.

No hay resultados aprobados/fallidos en esta fase de diseño. Registrar resultados y evidencias cuando se autorice una validación real.
