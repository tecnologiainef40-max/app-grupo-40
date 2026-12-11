# CLAUDE.md — VoleyPos (app del grupo 40)

Este archivo le explica a Claude (y a cualquier persona que llegue nueva al
proyecto) qué es esta app, cómo está construida y qué reglas hay que seguir.

## Qué es la app

**VoleyPos** es una app para gestionar el **entrenamiento, la periodización y el control de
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

En Supabase → Authentication → **URL Configuration**, la **Site URL** y las
**Redirect URLs** deben ser la dirección de la web en Cloudflare Pages. Si
no, el enlace del email de confirmación lleva a `localhost:3000`. La página
pide a Supabase volver a ella misma (`emailRedirectTo`) y explica en español
si el enlace ya se usó o caducó (cada enlace sirve una sola vez).

## Estructura de carpetas

- `index.html` — la página: inicio de sesión, barra de pestañas de colores con las 17 tablas (en 5 grupos),
  lista de registros y formulario para añadir uno. Todo en un archivo
  (HTML + CSS + JavaScript), sin compilación.
- `docs/` — documentación, incluido el modelo entidad-relación
  (`docs/modelo-er.png`), hecho por el grupo.
- `supabase/migraciones/` — scripts SQL numerados que crean y modifican la
  base de datos. Se ejecutan en orden (`001_...`, `002_...`, ...).

## Modelo de datos

Diagrama: `docs/modelo-er.png`. SQL en `supabase/migraciones/`, ya
aplicado en el proyecto Grupo-40:

- `001_tablas.sql` — las 17 tablas.
- `002_seguridad.sql` — RLS, políticas y funciones `crear_equipo` /
  `unirse_a_equipo`.
- `003_avisos_seguridad.sql` — mueve la parte con permisos especiales de
  esas funciones al esquema `privado` (corrige el aviso 0029 de Supabase).
- `004_permisos_tablas.sql` — da a `authenticated` permiso de tabla
  (leer, crear, modificar, borrar); sin él, RLS no llega ni a aplicarse.
  `anon` no tiene ninguno. Nadie tiene `TRUNCATE`.
- `005_posiciones.sql` — borra `posicion.descripcion_rol`, solo admite las
  posiciones Central, Receptor, Líbero, Opuesto y Colocador, y las crea.

Para cambiar la base de datos se añade una migración nueva (`006_...`);
nunca se editan las que ya están aplicadas.

**Planificación**

- `equipo` — cada equipo (nombre, categoría, temporada) y su
  `codigo_acceso` para que los entrenadores se unan.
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

- `posicion` — las 5 posiciones de juego (Central, Receptor, Líbero,
  Opuesto, Colocador), ya creadas, y sus requisitos físicos.
- `tarea_posicion` — a qué posiciones va destinada cada tarea
  (N:M "va destinado a").
- `jugador` — identificado por su DNI; pertenece a un equipo y tiene una
  posición.
- `lesion` — historial de lesiones de cada jugador (Jugador 1:N).

**Entrenadores y acceso**

- `entrenador` — perfil de cada entrenador: nombre, fecha de nacimiento y
  sexo (`masculino`, `femenino`, `otro` o `prefiero no decirlo`). Su clave
  `id_usuario` es el usuario de Supabase (`auth.users`), donde se guardan
  el email y la contraseña.
- `entrenador_equipo` — qué entrenador lleva qué equipo (N:M "entrena").
  Solo se rellena con las funciones `crear_equipo` y `unirse_a_equipo`.

**Respuesta a la sesión**

- `registro_sesion_jugador` — lo que registra cada jugador tras cada sesión
  (RPE individual y valoración en texto libre). Máximo un registro por
  jugador y sesión.
- `medicion_fatiga` — mediciones de fatiga de cada registro, 1:N. Cada
  una indica la prueba (`FAS`, `CMJ`, `LPT` o `IMTP`), qué se mide
  (`variable`, p. ej. altura o RSI-mod), el `valor` y la `unidad`.
  - **FAS** (Escala de evaluación de la fatiga) es **subjetiva**: un
    cuestionario de 10 preguntas puntuadas de 1 a 5; el `valor` es la suma,
    por eso solo admite de 10 a 50.
  - **CMJ** (salto con contramovimiento), **LPT** (transductor lineal de
    posición) e **IMTP** (tirón isométrico a medio muslo) son **objetivas**:
    pruebas físicas medidas con aparatos.

### Cómo leer el diagrama EC y pasarlo a tablas

**Grado** de una correspondencia (los números junto al rombo):

- **1:1** — cada elemento se relaciona como máximo con uno de la otra entidad.
- **1:n** — cada elemento de la 1ª se relaciona con varios de la 2ª, y cada
  uno de la 2ª con un solo elemento de la 1ª.
- **m:n** — cualquier elemento se relaciona con cualquiera de la otra.

**Obligatoriedad** (el punto al final de la línea):

> ⚠️ **Punto DENTRO de la entidad (dentro del rectángulo, junto a una
> rayita vertical) = participación OBLIGATORIA.**
> **Punto FUERA de la entidad (sobre la línea, antes del rectángulo) =
> participación OPCIONAL.**

Ejemplo: "Deportista •—participa en—|• Competición" significa que un
deportista puede no participar en ninguna competición (opcional), pero en
toda competición participa algún deportista (obligatorio).

**Reglas para obtener las tablas** (correspondencias binarias):

1. **1:1, las dos obligatorias** → una sola tabla; su clave puede ser
   cualquiera de las dos.
2. **1:1, una obligatoria y otra opcional** → dos tablas; la clave de la
   entidad opcional va como atributo en la tabla de la obligatoria.
3. **1:1, las dos opcionales** → tres tablas: una por entidad y otra para la
   correspondencia, con las claves de ambas.
4. **1:n, lado "n" obligatorio** → dos tablas; la clave del lado "1" va como
   clave foránea (obligatoria, `not null`) en la tabla del lado "n".
5. **1:n, lado "n" opcional** → tres tablas: una por entidad y otra para la
   correspondencia, con las claves de ambas.
6. **n:m** → tres tablas: una por entidad y otra intermedia con las claves
   de ambas (y los atributos de la correspondencia).

Cómo se ha aplicado en este proyecto:

- Todas las 1:n del diagrama (tiene, planifica, compuesto por, asigna a,
  sufre, genera, pertenece a, incluye) tienen la clave foránea dentro de la entidad
  "n", así que siguen la **regla 4**: la clave foránea es `not null`.
- "Clasifica en tipo" (ejercicio → pista / gimnasio) sigue la **regla 2**:
  `ejercicio_pista` y `ejercicio_gimnasio` usan `id_ejercicio` como clave.
- "Contiene", "va destinado a", "se compone de" y "entrena" siguen la
  **regla 6**.
- `entrenador` usa como clave el usuario de Supabase (regla 2: todo
  entrenador es un usuario, pero no todo usuario tiene perfil).

Obligatoriedades acordadas por el grupo:

| Correspondencia | Entidad | Punto | Significado |
|---|---|---|---|
| tiene | EQUIPO | fuera | Puede haber equipos sin microciclos |
| | MICROCICLO | dentro | Todo microciclo es de un equipo |
| compuesto por | EQUIPO | fuera | Puede haber equipos sin jugadores |
| | JUGADOR | dentro | Todo jugador pertenece a un equipo |
| planifica | MICROCICLO | fuera | Puede haber microciclos sin sesiones |
| | SESIÓN | dentro | Toda sesión está en un microciclo |
| contiene | SESIÓN | fuera | Puede haber sesiones sin tareas |
| | TAREA | fuera | Puede haber tareas sin usar (biblioteca) |
| asigna a | JUGADOR | dentro | Todo jugador tiene una posición |
| | POSICIÓN | fuera | Puede haber posiciones sin jugadores |
| va destinado a | POSICIÓN | fuera | Puede haber posiciones sin tareas específicas |
| | TAREA | fuera | Puede haber tareas generales, sin posición |
| sufre | JUGADOR | fuera | Puede haber jugadores sin lesiones |
| | LESIÓN | dentro | Toda lesión es de un jugador |
| genera | JUGADOR | fuera | Puede haber jugadores sin registros |
| | REGISTRO | dentro | Todo registro es de un jugador |
| pertenece a | SESIÓN | fuera | Puede haber sesiones sin registros (futuras) |
| | REGISTRO | dentro | Todo registro es de una sesión |
| se compone de | TAREA | dentro | Toda tarea tiene al menos un ejercicio |
| | EJERCICIO | fuera | Puede haber ejercicios sin usar (biblioteca) |
| clasifica en tipo | EJERCICIO | fuera | No todo ejercicio es de pista / de gimnasio |
| | EJERCICIO_PISTA / _GIMNASIO | dentro | Todo ejercicio de pista / gimnasio es un ejercicio |
| incluye | REGISTRO | fuera | Puede haber registros sin mediciones de fatiga |
| | MEDICIÓN_FATIGA | dentro | Toda medición es de un registro |
| entrena | EQUIPO | fuera | Puede haber equipos sin entrenador |
| | ENTRENADOR | fuera | Puede haber entrenadores sin equipo (todavía) |

- Las obligatoriedades "dentro" de las 1:n y de las 1:1 se cumplen con las
  claves foráneas `not null` (reglas 4 y 2).
- **"Toda tarea tiene al menos un ejercicio"** no se puede imponer solo con
  claves foráneas: obligaría a crear la tarea y su primer ejercicio a la
  vez. Lo tiene que controlar la app (no guardar una tarea sin ejercicios).

### Seguridad: cada entrenador ve solo sus equipos

0. El entrenador inicia sesión y rellena su perfil en la tabla
   `entrenador` (sin perfil no puede crear ni unirse a equipos).
1. Crea un equipo con
   `supabase.rpc('crear_equipo', { p_nombre: 'Senior A' })`. Queda como
   entrenador del equipo, que recibe un `codigo_acceso` (8 caracteres).
2. Comparte ese código con los demás entrenadores del equipo.
3. Cada uno lo introduce con
   `supabase.rpc('unirse_a_equipo', { p_codigo: 'A3F09B1C' })`.

Las políticas RLS de `002_seguridad.sql` hacen el resto:

- **Perfil** (`entrenador`): cada uno crea y edita solo el suyo, y ve el
  de los entrenadores de sus equipos.
- **Datos de un equipo** (equipo, jugadores, lesiones, microciclos,
  sesiones, tareas de cada sesión, registros y mediciones de fatiga): solo los ven y editan los
  entrenadores de ese equipo.
- **Biblioteca común** (posiciones, tareas, ejercicios y sus relaciones):
  la comparten todos los entrenadores con sesión.
- **Sin sesión** (`anon`): no se ve nada.

### Convenciones para la base de datos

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
