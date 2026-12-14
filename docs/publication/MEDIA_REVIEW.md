# Procedencia y condiciones de recursos multimedia

Autor del proyecto: Renso Abel Rivas Miranda. Revisión para el primer commit autorizado.

## Banner original provisional incluido

`assets/images/login_banner.png` es ahora una composición geométrica original de **272 × 110 píxeles**: montañas, árbol y tres contenedores, dibujados con primitivas de System.Drawing. No utiliza imágenes, fuentes ni iconos externos. Se incluyen el [generador](generate-original-banner.ps1) y la [procedencia con hash](../../assets/images/login_banner.provenance.json).

El banner anterior derivaba de una imagen de **Pinterest**, editada para EcoQuest, sin autor o licencia original acreditados. Se conserva únicamente en `.publication-work/private-media/`, excluido de Git. Su autorización sigue pendiente y no se publica. No se usó como entrada para generar el reemplazo original.

El reemplazo autorizado conserva la ruta y dimensiones que utilizan la interfaz y las fixtures. La validación con este recurso se documenta en [RELEASE_VERIFICATION.md](RELEASE_VERIFICATION.md). El generador se puede ejecutar en Windows mediante `powershell -NoProfile -ExecutionPolicy Bypass -File docs/publication/generate-original-banner.ps1`; no cambia la política persistente del sistema.

## Recompensas generadas con IA

Los cuatro JPEG de `assets/images/rewards/` tienen procedencia registrada en `provenance.json` como generados con image_gen para EcoQuest, incluidos sus prompts:

- ornamental_plant.jpg;
- recycling_kit.jpg;
- reusable_bag.jpg;
- reusable_bottle.jpg.

Se revisaron visualmente: representan productos genéricos, sin personas o marcas visibles identificadas en esta inspección. Se mantienen declarados como imágenes generadas con IA, sin presentarlos como fotografías de recompensas reales entregadas.

Los [términos del servicio de generación](https://openai.com/policies/terms-of-use/) describen derechos y responsabilidades sobre resultados; esta revisión no constituye certificación de exclusividad ni garantiza ausencia de derechos de terceros. El archivo de procedencia se conserva y no se asigna una licencia general al proyecto.

## Iconos y recursos de plantilla

Se inventariaron **41 recursos** en assets y plataformas. Nueve coinciden byte a byte con plantillas del SDK Flutter instalado. Otros 27 corresponden visualmente a la familia de iconos estándar de Flutter en iOS, macOS, Windows y web; no se estableció una coincidencia exacta de versión/hash para estos últimos y se registra esa inferencia, en lugar de declarar que todos tienen hash idéntico.

Se conserva el aviso de terceros [FLUTTER_THIRD_PARTY_NOTICE.txt](FLUTTER_THIRD_PARTY_NOTICE.txt), copiado del SDK. Ese aviso se refiere a los recursos y software de Flutter, **no licencia el código propio de EcoQuest**. Los iconos Flutter no se presentan como marcas creadas por el autor ni como aval de Google/Flutter al proyecto.

Inventario por archivo, hash, fuente y criterio: [MEDIA_INVENTORY.json](MEDIA_INVENTORY.json).

## Metadatos

La inspección histórica de propiedades de 40 imágenes PNG/JPEG no detectó los indicadores revisados de correo personal, carpeta de usuario, GPS, autor de cámara, serial o comentario de usuario. El inventario actualizado comprueba que el nuevo banner no contiene bloques de texto/EXIF PNG. Algunas imágenes de terceros contienen EXIF/XMP o texto de proveedor; no se eliminaron sus metadatos ni avisos de origen.

[MEDIA_METADATA_REVIEW.json](MEDIA_METADATA_REVIEW.json) registra la inspección sin publicar valores privados. No se afirma un análisis forense exhaustivo de todas las extensiones XMP/C2PA ni una comprobación legal de cada imagen.

Los mapas se solicitan a OpenStreetMap en ejecución; no se incluyen teselas ni capturas del dispositivo como recursos del repositorio. Se conserva la atribución de la aplicación y las referencias a condiciones del proveedor.
