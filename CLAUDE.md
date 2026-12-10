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

Diagrama: `docs/modelo-er.png`. SQL: `supabase/migraciones/001_tablas.sql`
(tablas) y `002_seguridad.sql` (RLS y políticas).

**Planificación**

- `equipo` — cada equipo (nombre, categoría, temporada).
- `microciclo_planificacion` — una semana de planificación de un equipo
  (nº de semana, fase de periodización, objetivo, fechas). Equipo 1:N.
- `sesion_de_entrenamiento` — una sesión dentro de un microciclo (fecha,
  hora, duración, objetivo, intensidad). Microciclo 1:N.
- `tarea_de_entrenamiento` — catálogo de tareas reutilizables.
- `sesion_tarea` — qué tareas tiene cada sesión, con orden, duración,
  series, repeticiones, carga y RPE esperado (N:M "contiene").
- `ejercicio_de_entrenamiento` — catálogo de ejercicios, con dos subtipos
  1:1: `ejercicio_pista` (nº jugadores, espacio, acción táctica) y
  `ejercicio_gimnasio` (grupo muscular, %1RM, carácter del esfuerzo,
  vector de fuerza).
- `tarea_ejercicio` — de qué ejercicios se compone cada tarea, con series y
  repeticiones (N:M "se compone de").

**Jugadores**

- `posicion` — posiciones de juego y sus requisitos.
- `tarea_posicion` — a qué posiciones va destinada cada tarea
  (N:M "va destinado a").
- `jugador` — identificado por su DNI; pertenece a un equipo y tiene una
  posición.
- `lesion` — historial de lesiones de cada jugador (Jugador 1:N).

**Respuesta a la sesión**

- `registro_sesion_jugador` — lo que registra cada jugador tras cada sesión
  (RPE individual, valoración, fatiga neuromuscular). Máximo un registro por
  jugador y sesión.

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
