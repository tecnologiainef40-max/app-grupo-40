# CLAUDE.md — App del grupo 40

Este archivo le explica a Claude (y a cualquier persona que llegue nueva al
proyecto) qué es esta app, cómo está construida y qué reglas hay que seguir.

## Qué es la app

Una app para gestionar el **entrenamiento, la periodización y el control de
carga y fatiga** en uno o varios equipos de voleibol. Permite:

- Organizar la planificación semanal en **microciclos**, **sesiones** y
  **tareas**, diferenciando el trabajo de **pista** y de **gimnasio**.
- Adaptar el trabajo a la **posición** de cada jugador y a su **estado físico
  o lesiones**.
- Registrar la **respuesta individual tras cada sesión**: asistencia, RPE,
  valoración y fatiga neuromuscular.

El objetivo es optimizar el rendimiento y prevenir lesiones.

## Miembros del grupo

- Jorge Seijo
- David Valcarcel
- Lucas Wünschmann

## Tecnología

- **Página estática** hecha con HTML, CSS y JavaScript. **Sin compilación**:
  no hay npm, ni bundler, ni framework. Los archivos se sirven tal cual.
- **Supabase** como base de datos (PostgreSQL) y autenticación. La librería
  `supabase-js` se carga **desde un CDN** con una etiqueta `<script>`.
- **Cloudflare Pages** para publicar la web.

### Conexión a Supabase

- Proyecto: `Grupo-40` (organización Grupo-40, región `eu-west-2`, Londres)
- Project URL: `https://wbjngstysutfwvsqophe.supabase.co`
- Publishable key: `sb_publishable_AnSbYuiXWvHoSUY1kUc1zw_PdGeFlJ8`

Estas dos piezas **son públicas a propósito**: van en el JavaScript de la
página y cualquiera puede verlas. Lo que protege los datos son las políticas
RLS de cada tabla. La **secret key** no se anota aquí ni en ningún otro sitio
del repositorio.

## Estructura de carpetas

- `docs/` — documentación, incluido el modelo entidad-relación
  (`docs/modelo-er.png`), hecho por el grupo.
- `supabase/migraciones/` — scripts SQL numerados que crean y modifican la
  base de datos. Se ejecutan en orden (`001_...`, `002_...`, ...).

## Modelo de datos

_Pendiente: se completará a partir de `docs/modelo-er.png`._

Convenciones para la base de datos:

- Nombres de tablas y columnas **en español, en minúsculas y sin tildes**
  (por ejemplo `jugador`, `sesion`, `posicion`).

## Reglas para Claude

1. **Explica cada cambio pensando en principiantes.** Di qué has cambiado,
   por qué, y define los términos técnicos (clave primaria, RLS, migración...)
   la primera vez que aparezcan.
2. **No cambies las tablas de la base de datos sin aprobación del grupo.**
   Esto incluye crear, borrar o modificar tablas, columnas, claves o
   políticas, tanto en los archivos de migración ya aprobados como
   directamente en Supabase. Propón el cambio y espera a que digamos que sí.
3. **No uses nunca la secret key (clave secreta / `service_role`) de
   Supabase.** La página es pública: cualquier clave que pongamos en el
   código la puede ver cualquiera. Usa solo la clave pública
   (`anon` / publishable) y deja que la seguridad la hagan las políticas RLS.
