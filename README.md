# Trazo-DBA | Auditoría y remediación de bases de datos

![MySQL](https://img.shields.io/badge/MySQL-8.4-4479A1?logo=mysql&logoColor=white)
![SQL](https://img.shields.io/badge/SQL-Database-blue)
![macOS](https://img.shields.io/badge/macOS-Compatible-black?logo=apple)
![Windows](https://img.shields.io/badge/Windows-Compatible-0078D6)
![Estado](https://img.shields.io/badge/Estado-Completado-success)

## Descripción del proyecto

Trazo-DBA es un proyecto de auditoría, administración y remediación de una base de datos MySQL en un entorno simulado de producción.

Trazo representa una plataforma ficticia de gestión de proyectos de software que presta servicios a 60 organizaciones y aproximadamente 6,000 usuarios.

El proyecto parte de un incidente crítico: la eliminación accidental de 550,000 comentarios de producción, acompañada de fallos en los mecanismos de respaldo, sincronización, seguridad y monitoreo.

Como equipo de consultoría DBA, realizamos un diagnóstico integral, recuperamos la información disponible, corregimos vulnerabilidades y verificamos los resultados de las soluciones implementadas.

## Resultados principales

| Indicador | Resultado |
|---|---:|
| Comentarios recuperados | 531,638 |
| Porcentaje de recuperación | 96.66 % |
| Asociaciones duplicadas eliminadas | 80,000 |
| Hallazgos de auditoría | 25 |
| Hallazgos críticos | 7 |
| Llaves foráneas implementadas | 9 |
| Roles de seguridad creados | 5 |
| Respaldos inválidos identificados | 156 |
| Filas sincronizadas en la réplica | 978,890 |
| Tiempo de restauración medido | 45.24 segundos |
| Verificaciones finales satisfactorias | 25/25 |

Los resultados corresponden al entorno académico de pruebas.

## Tecnologías utilizadas

- MySQL Server 8.4
- MySQL Workbench
- SQL
- Bash
- Windows Batch
- mysqldump
- Git y GitHub
- macOS y Windows

## Desarrollo del proyecto

### 1. Arquitectura e integridad de datos

- Diagnóstico de la estructura original de la base de datos.
- Identificación y eliminación de registros duplicados.
- Verificación de registros huérfanos.
- Implementación de llaves primarias y foráneas.
- Incorporación de restricciones CHECK, UNIQUE y NOT NULL.
- Pruebas de rechazo de registros inconsistentes.

### 2. Espacio y disponibilidad

- Análisis del almacenamiento ocupado por tablas e índices.
- Estimación del crecimiento mensual y anual.
- Identificación de tablas candidatas a fragmentación.
- Definición de objetivos de recuperación RTO y RPO.
- Propuesta de separación física de los entornos de producción y réplica.

### 3. Seguridad y monitoreo

- Auditoría de usuarios y privilegios.
- Implementación del principio de mínimo privilegio.
- Creación de cinco roles según las funciones de los usuarios.
- Protección de la réplica mediante el modo de solo lectura.
- Implementación de triggers para auditoría de eliminaciones.
- Monitoreo automático de respaldos y sincronización.
- Generación de alertas ante fallos.

### 4. Respaldo y recuperación

- Generación de respaldos lógicos mediante mysqldump.
- Recuperación de 531,638 comentarios desde la réplica.
- Implementación de respaldos completos e incrementales de registros nuevos.
- Validación del tamaño de los archivos y códigos de salida.
- Restauración en una base de datos de pruebas.
- Comparación de conteos, restricciones y checksums.
- Documentación de un plan de recuperación ante desastres (DRP).

### 5. Afinación y optimización

- Análisis de planes de ejecución mediante EXPLAIN.
- Implementación de índices compuestos.
- Eliminación de índices redundantes.
- Comparación de tiempos de ejecución.
- Revisión de parámetros del servidor.
- Ajuste del umbral de registro de consultas lentas.

## Optimización del rendimiento

Se evaluaron tres consultas críticas en diferentes escenarios de indexación.

| Consulta | Sin índices | Solo llave foránea | Índice compuesto | Mejora aproximada |
|---|---:|---:|---:|---:|
| Issues abiertos de un proyecto | 203.483 ms | 1.784 ms | 1.361 ms | 150x |
| Comentarios de un issue | 442.287 ms | 0.129 ms | 0.093 ms | 4,756x |
| Issues pendientes de un usuario | 105.139 ms | 0.248 ms | 0.171 ms | 615x |

Estas mediciones corresponden al ambiente de pruebas y pueden variar según el hardware, la configuración del servidor y la carga de trabajo.

![Resultados de optimización](evidence/U5_Tiempos_Tres_Escenarios.png)

## Recuperación e integridad

De los 550,000 comentarios originales, fue posible recuperar 531,638 utilizando la información disponible en la réplica.

Los 18,362 comentarios restantes no pudieron recuperarse debido a la ausencia de respaldos válidos y a los fallos previos de sincronización.

La restauración fue validada mediante la comparación de registros, restricciones y checksums entre producción y la base restaurada.

![Verificación de restauración](evidence/U4_Restauracion_PASA.png)

## Verificación final

Se realizaron 25 comprobaciones para validar las correcciones implementadas durante la auditoría.

Todas las verificaciones fueron reportadas como satisfactorias en el entorno de pruebas.

![Verificación final](evidence/Verificacion_Final_PASA.png)

## Estructura del repositorio

```text
Trazo-DBA/
├── docs/
│   ├── Instructivo_Trazo.pdf
│   ├── Trazo_Informe_Final_Publico.pdf
│   └── Trazo_Tabla_de_hallazgos_Publica.pdf
├── evidence/
├── presentation/
├── scripts/
│   ├── macos/
│   ├── Scripts SQL y Batch del 00 al 20
│   └── LEEME.txt
├── .gitignore
├── LEEME.txt
└── README.md
```

## Documentación

- [Informe técnico completo](docs/Trazo_Informe_Final_Publico.pdf)
- [Tabla de hallazgos de auditoría](docs/Trazo_Tabla_de_hallazgos_Publica.pdf)
- [Instructivo de ejecución](docs/Instructivo_Trazo.pdf)
- [Presentación del proyecto](presentation/Trazo_La_noche_en_que_se_borro_produccion.pdf)
- [Evidencias técnicas](evidence/)
- [Scripts de implementación](scripts/)

## Ejecución del proyecto

### Requisitos

- MySQL Server 8.4 recomendado.
- MySQL Workbench.
- Acceso administrativo a una instancia de pruebas.
- Aproximadamente 2 GB de almacenamiento disponible.

### Procedimiento general

1. Clonar o descargar el repositorio.
2. Configurar una instancia local de MySQL destinada exclusivamente a pruebas.
3. Sustituir los marcadores `<CAMBIAR_PASSWORD>` por contraseñas seguras.
4. Configurar las rutas y credenciales necesarias para los scripts de respaldo.
5. Ejecutar los scripts numerados del 00 al 20 siguiendo el instructivo.
6. Comprobar los resultados de la verificación final.

El instructivo original está orientado a Windows. En esta versión, los archivos se encuentran en la carpeta `scripts/`, y se incluyen alternativas para macOS.

> **Advertencia:** Este proyecto contiene instrucciones destructivas como DROP DATABASE y TRUNCATE TABLE, necesarias para reproducir el escenario académico. No debe ejecutarse en servidores reales de producción ni en instancias que contengan información importante.

## Limitaciones y trabajo futuro

- La réplica implementada funciona como una copia lógica dentro de la misma instancia, no como una solución de alta disponibilidad.
- Se propone implementar replicación nativa en un servidor independiente.
- Los respaldos incrementales implementados tienen un alcance limitado a registros nuevos; se propone utilizar binary logs para una estrategia de recuperación más completa.
- Se recomienda reforzar el aislamiento de datos entre organizaciones.
- La fragmentación y el archivado histórico se plantean como estrategias futuras de escalabilidad.
- No fue posible recuperar la totalidad de los comentarios eliminados.

## Autores

### Colaboración y desarrollo del proyecto

El proyecto fue desarrollado de manera conjunta por ambos integrantes, utilizando MySQL Workbench como herramienta principal de trabajo, debido a su adecuación al contexto académico y a las necesidades de administración, diagnóstico y remediación de bases de datos.

El repositorio de GitHub fue creado posteriormente a la finalización del proyecto con el propósito de documentar, preservar y presentar los resultados como parte de nuestros portafolios profesionales.

Por esta razón, el historial de commits no refleja la totalidad del proceso de desarrollo ni las contribuciones individuales. Los scripts, las pruebas, la documentación y los resultados presentados son producto del trabajo colaborativo de ambos autores.

- **Alan Castillo Camet** — [GitHub](https://github.com/alanccamet)
- **Mauricio Omar Báez Villanueva** — [GitHub](https://github.com/mauriciobaezv)

**Universidad Nacional Autónoma de México (UNAM)**  
Facultad de Estudios Superiores Acatlán  
Licenciatura en Matemáticas Aplicadas y Computación  
Noviembre de 2026.

## Uso de inteligencia artificial

Durante el desarrollo del proyecto se utilizó ChatGPT como herramienta de apoyo para el aprendizaje de procedimientos, preparación de consultas, diagnóstico de problemas y verificación de resultados.

La ejecución de los procedimientos, las pruebas y la implementación fueron realizadas por los integrantes del equipo.

## Contexto académico

Este repositorio tiene fines educativos y de portafolio profesional. La empresa, los datos y el incidente corresponden a un escenario simulado de administración de bases de datos.