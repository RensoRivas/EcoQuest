# Revisión del primer commit de EcoQuest

Repositorio: https://github.com/RensoRivas/EcoQuest.git · rama `main`.

Autor: Renso Abel Rivas Miranda. Universidad Continental, Ingeniería de Sistemas e Informática, Taller de Proyectos 2.

El titular autorizó el primer commit y la publicación. Este documento registra la revisión anterior al commit; el identificador publicado se comprueba mediante Git después del push. Los resultados de ejecución están en [RELEASE_VERIFICATION.md](RELEASE_VERIFICATION.md).

## Banner y conservación

Se sustituyó el banner por una composición geométrica original de **272 × 110**, creada exclusivamente con primitivas de System.Drawing. Se incluyen el PNG, su [procedencia](../../assets/images/login_banner.provenance.json) y [generador reproducible](generate-original-banner.ps1). No se usó la imagen anterior como entrada. La interfaz conserva su ruta, dimensiones y componentes.

El anterior banner derivado de Pinterest se conserva bajo `.publication-work/private-media/`, excluido de Git. Su licencia original sigue sin acreditarse y no se autoriza ni se distribuye ese recurso. La copia privada se comprobó antes de reemplazar el asset.

## Alcance del índice

[STAGED_FILES.txt](STAGED_FILES.txt) contiene el inventario completo y [STAGED_REVIEW.json](STAGED_REVIEW.json), sus comprobaciones. Se incluyen código Flutter, plataformas, pruebas, documentación técnica, README académico, configuración de ejemplo, recursos con procedencia y **siete migraciones canónicas**, contrastadas por SHA-256 con el manifiesto validado.

Se excluyen credenciales privadas, `.env` real, configuraciones personales, snapshots privados, respaldos, clústeres, preferencias del dispositivo, cachés, dependencias descargadas, paquetes compilados y el banner anterior. Los archivos excluidos se conservan localmente. Las evidencias técnicas públicas son resúmenes revisados; algunos documentos históricos enlazan evidencia privada que no se distribuye.

Los 127 archivos de aplicación, pruebas y configuración comparados con la implementación validada permanecen idénticos. El cambio visual autorizado se limita al recurso provisional. No se ejecutan migraciones ni operaciones Cloud, ni se alteran datos, Auth o SMTP.

## Secretos, identidad y metadatos

Se usa **Gitleaks 8.30.1**, descargado del release oficial y comprobado mediante SHA-256. La revisión independiente analiza el diff staged, con redacción y las reglas predeterminadas. [STAGED_SECRET_SCAN.json](STAGED_SECRET_SCAN.json) registra el resultado. Los logs completos permanecen privados.

La primera revisión detectó tres falsos positivos: identificadores de SharedPreferences. La excepción exige las tres rutas concretas y las declaraciones exactas; no excluye archivos o carpetas completos. Una revisión por patrones no garantiza detectar cualquier secreto desconocido.

La revisión de blobs comprueba que no haya rutas de carpetas personales o correos personales de los dominios examinados. Solo se publica la identidad académica autorizada; Git usa un correo noreply. Se conserva intacta la configuración Git global. El identificador y la clave publicable Supabase no son secretos, y no conceden acceso administrativo.

## Licencias y límites

No se añade licencia general al proyecto, por decisión del titular. Los avisos de terceros de Flutter y la procedencia IA de recompensas permanecen incluidos. [MEDIA_REVIEW.md](MEDIA_REVIEW.md) distingue procedencia comprobada e inferida.

Las pruebas automatizadas no sustituyen la aceptación nativa de Auth real en Android, que sigue pendiente. Los módulos de negocio siguen utilizando almacenamiento local. Esta publicación no declara una aplicación municipal operativa ni una migración de todos los repositorios Flutter a Cloud.
