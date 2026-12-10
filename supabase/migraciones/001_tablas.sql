-- =====================================================================
-- 001_tablas.sql
-- Crea las tablas de la app a partir del modelo entidad-relación
-- (docs/modelo-er.png).
--
-- Convenciones:
--   * Nombres en español, minúsculas y sin tildes.
--   * Las claves primarias numéricas (id_...) se generan solas
--     ("generated always as identity"): la base de datos pone 1, 2, 3...
--   * Cada clave foránea dice qué pasa al borrar la fila a la que apunta
--     (ON DELETE). Ver la explicación en el Pull Request / CLAUDE.md.
--
-- Paso del diagrama a tablas (reglas de los apuntes):
--   * 1:n con el lado "n" obligatorio (REGLA 4): la clave del lado "1" va
--     como clave foranea NOT NULL en la tabla del lado "n". Es el caso de
--     todas las 1:n del diagrama, porque en todas habeis puesto la clave
--     foranea (en rojo) dentro de la entidad "n".
--   * 1:1 con un lado obligatorio (REGLA 2): EJERCICIO -> PISTA/GIMNASIO.
--   * n:m (REGLA 6): tabla intermedia con las dos claves.
--
-- Orden: primero las tablas que no dependen de nadie, después las que
-- apuntan a ellas (una clave foránea solo puede apuntar a una tabla que
-- ya existe).
-- =====================================================================


-- ---------------------------------------------------------------------
-- EQUIPO
-- ---------------------------------------------------------------------
create table equipo (
  id_equipo     bigint generated always as identity primary key,
  nombre        text not null,
  categoria     text,
  temporada     text,           -- por ejemplo '2026/27'
  -- Codigo que los entrenadores usan para unirse al equipo. Se genera solo (8 caracteres, p. ej. 'A3F09B1C').
  codigo_acceso text not null unique
                  default upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 8))
);


-- ---------------------------------------------------------------------
-- ENTRENADOR
--   Perfil de cada entrenador. Sus datos de acceso (email, contrasena)
--   los guarda Supabase en auth.users; aqui solo va lo demas.
--   USUARIO 1 --es-- 1 ENTRENADOR (REGLA 2): todo entrenador es un
--   usuario, pero no todo usuario ha completado su perfil. Por eso
--   id_usuario es a la vez clave primaria y clave foranea.
-- ---------------------------------------------------------------------
create table entrenador (
  id_usuario uuid primary key
               references auth.users (id)
               on delete cascade,
  nombre     text not null,
  fnac       date,                 -- fecha de nacimiento
  sexo       text
               check (sexo in ('masculino', 'femenino', 'otro',
                               'prefiero no decirlo'))
);


-- ---------------------------------------------------------------------
-- ENTRENA  -> tabla ENTRENADOR_EQUIPO
--   n:m (REGLA 6): un entrenador puede llevar varios equipos y un equipo
--   puede tener varios entrenadores.
-- ---------------------------------------------------------------------
create table entrenador_equipo (
  id_usuario uuid not null
               references entrenador (id_usuario)
               on delete cascade,
  id_equipo  bigint not null
               references equipo (id_equipo)
               on delete cascade,
  primary key (id_usuario, id_equipo)
);

create index entrenador_equipo_id_equipo_idx on entrenador_equipo (id_equipo);


-- ---------------------------------------------------------------------
-- POSICION  (colocador, opuesto, central, receptor, libero...)
-- ---------------------------------------------------------------------
create table posicion (
  id_posicion        bigint generated always as identity primary key,
  nombre_posicion    text not null unique,
  descripcion_rol    text,
  requisitos_fisicos text
);


-- ---------------------------------------------------------------------
-- JUGADOR
--   EQUIPO 1 --compuesto por-- n JUGADOR   -> FK id_equipo
--   JUGADOR n --asigna a-- 1 POSICION      -> FK id_posicion
-- ---------------------------------------------------------------------
create table jugador (
  dni_jugador            text primary key,
  id_equipo              bigint not null
                           references equipo (id_equipo)
                           on delete restrict,
  id_posicion            bigint not null
                           references posicion (id_posicion)
                           on delete restrict,
  nombre                 text not null,
  fnac                   date,             -- fecha de nacimiento
  altura                 integer           -- en centimetros
                           check (altura > 0),
  peso                   numeric(5,2)      -- en kilos
                           check (peso > 0),
  objetivos_individuales text,
  perfil_fisico          text
);

create index jugador_id_equipo_idx   on jugador (id_equipo);
create index jugador_id_posicion_idx on jugador (id_posicion);


-- ---------------------------------------------------------------------
-- LESION
--   JUGADOR 1 --sufre-- n LESION   -> FK dni_jugador
-- ---------------------------------------------------------------------
create table lesion (
  id_lesion             bigint generated always as identity primary key,
  dni_jugador           text not null
                          references jugador (dni_jugador)
                          on update cascade
                          on delete cascade,
  tipo_lesion           text not null,
  zona_anatomica        text,
  fecha_baja            date not null,
  fecha_alta_medica     date,              -- vacia mientras siga lesionado
  limitaciones          text,
  estado_disponibilidad text,
  check (fecha_alta_medica is null or fecha_alta_medica >= fecha_baja)
);

create index lesion_dni_jugador_idx on lesion (dni_jugador);


-- ---------------------------------------------------------------------
-- MICROCICLO_PLANIFICACION
--   EQUIPO 1 --tiene-- n MICROCICLO   -> FK id_equipo
-- ---------------------------------------------------------------------
create table microciclo_planificacion (
  id_microciclo      bigint generated always as identity primary key,
  id_equipo          bigint not null
                       references equipo (id_equipo)
                       on delete cascade,
  num_semana         integer not null check (num_semana > 0),
  fase_periodizacion text,
  objetivo_principal text,
  fecha_inicio       date not null,
  fecha_fin          date not null,
  check (fecha_fin >= fecha_inicio)
);

create index microciclo_planificacion_id_equipo_idx
  on microciclo_planificacion (id_equipo);


-- ---------------------------------------------------------------------
-- SESION_DE_ENTRENAMIENTO
--   MICROCICLO 1 --planifica-- n SESION   -> FK id_microciclo
-- ---------------------------------------------------------------------
create table sesion_de_entrenamiento (
  id_sesion     bigint generated always as identity primary key,
  id_microciclo bigint not null
                  references microciclo_planificacion (id_microciclo)
                  on delete cascade,
  fecha         date not null,
  hora          time,
  duracion      integer check (duracion > 0),   -- en minutos
  objetivo      text,
  intensidad    text
);

create index sesion_de_entrenamiento_id_microciclo_idx
  on sesion_de_entrenamiento (id_microciclo);


-- ---------------------------------------------------------------------
-- TAREA_DE_ENTRENAMIENTO  (catalogo de tareas reutilizables)
-- ---------------------------------------------------------------------
create table tarea_de_entrenamiento (
  id_tarea     bigint generated always as identity primary key,
  nombre_tarea text not null,
  tipo_tarea   text,
  objetivo     text
);


-- ---------------------------------------------------------------------
-- EJERCICIO_DE_ENTRENAMIENTO  (catalogo de ejercicios)
-- ---------------------------------------------------------------------
create table ejercicio_de_entrenamiento (
  id_ejercicio bigint generated always as identity primary key,
  nombre       text not null,
  video_url    text,
  descripcion  text,
  material     text
);


-- ---------------------------------------------------------------------
-- EJERCICIO_PISTA  (subtipo de EJERCICIO, relacion 1:1 "clasifica en tipo")
--   Su clave primaria es a la vez clave foranea al ejercicio general.
-- ---------------------------------------------------------------------
create table ejercicio_pista (
  id_ejercicio   bigint primary key
                   references ejercicio_de_entrenamiento (id_ejercicio)
                   on delete cascade,
  num_jugadores  integer check (num_jugadores > 0),
  espacio        text,
  accion_tactica text
);


-- ---------------------------------------------------------------------
-- EJERCICIO_GIMNASIO  (subtipo de EJERCICIO, relacion 1:1 "clasifica en tipo")
--   %1RM se llama porcentaje_1rm: el simbolo % no vale en un nombre.
-- ---------------------------------------------------------------------
create table ejercicio_gimnasio (
  id_ejercicio      bigint primary key
                      references ejercicio_de_entrenamiento (id_ejercicio)
                      on delete cascade,
  grupo_muscular    text,
  porcentaje_1rm    numeric(5,2) check (porcentaje_1rm between 0 and 100),
  caracter_esfuerzo text,
  vector_fuerza     text
);


-- =====================================================================
-- Tablas intermedias de las relaciones N:M
-- =====================================================================

-- ---------------------------------------------------------------------
-- SESION_TAREA  (relacion N:M "contiene": SESION m -- n TAREA)
--   Una sesion contiene varias tareas y una tarea se usa en varias
--   sesiones. Los atributos de la relacion (orden, series...) van aqui.
-- ---------------------------------------------------------------------
create table sesion_tarea (
  id_sesion    bigint not null
                 references sesion_de_entrenamiento (id_sesion)
                 on delete cascade,
  id_tarea     bigint not null
                 references tarea_de_entrenamiento (id_tarea)
                 on delete restrict,
  orden        integer check (orden > 0),
  duracion     integer check (duracion > 0),    -- en minutos
  series       integer check (series > 0),
  repeticiones integer check (repeticiones > 0),
  carga        text,                            -- p. ej. '70% 1RM' o '40 kg'
  rpe_esperado numeric(3,1) check (rpe_esperado between 0 and 10),
  primary key (id_sesion, id_tarea)
);

create index sesion_tarea_id_tarea_idx on sesion_tarea (id_tarea);


-- ---------------------------------------------------------------------
-- TAREA_POSICION  (relacion N:M "va destinado a": POSICION m -- n TAREA)
-- ---------------------------------------------------------------------
create table tarea_posicion (
  id_posicion bigint not null
                references posicion (id_posicion)
                on delete cascade,
  id_tarea    bigint not null
                references tarea_de_entrenamiento (id_tarea)
                on delete cascade,
  primary key (id_posicion, id_tarea)
);

create index tarea_posicion_id_tarea_idx on tarea_posicion (id_tarea);


-- ---------------------------------------------------------------------
-- TAREA_EJERCICIO  (relacion N:M "se compone de": TAREA m -- n EJERCICIO)
-- ---------------------------------------------------------------------
create table tarea_ejercicio (
  id_tarea     bigint not null
                 references tarea_de_entrenamiento (id_tarea)
                 on delete cascade,
  id_ejercicio bigint not null
                 references ejercicio_de_entrenamiento (id_ejercicio)
                 on delete restrict,
  series       integer check (series > 0),
  repeticiones integer check (repeticiones > 0),
  primary key (id_tarea, id_ejercicio)
);

create index tarea_ejercicio_id_ejercicio_idx on tarea_ejercicio (id_ejercicio);


-- ---------------------------------------------------------------------
-- REGISTRO_SESION_JUGADOR
--   JUGADOR 1 --genera-- n REGISTRO       -> FK dni_jugador
--   SESION  1 --pertenece a-- n REGISTRO  -> FK id_sesion
--   En la practica resuelve la N:M entre JUGADOR y SESION. Tiene su propia
--   clave (id_registro) y ademas un UNIQUE para que no haya dos registros
--   del mismo jugador en la misma sesion.
-- ---------------------------------------------------------------------
create table registro_sesion_jugador (
  id_registro          bigint generated always as identity primary key,
  dni_jugador          text not null
                         references jugador (dni_jugador)
                         on update cascade
                         on delete cascade,
  id_sesion            bigint not null
                         references sesion_de_entrenamiento (id_sesion)
                         on delete cascade,
  rpe_individual       numeric(3,1) check (rpe_individual between 0 and 10),
  valoracion           text,          -- texto libre
  unique (dni_jugador, id_sesion)
);

create index registro_sesion_jugador_id_sesion_idx
  on registro_sesion_jugador (id_sesion);


-- ---------------------------------------------------------------------
-- MEDICION_FATIGA  (NO esta en el diagrama: sustituye al atributo
--   Fatiga_Neuromuscular de REGISTRO_SESION_JUGADOR)
--   REGISTRO 1 --tiene-- n MEDICION, con MEDICION obligatoria (REGLA 4):
--   toda medicion es de un registro; un registro puede tener 0, 1 o
--   varias mediciones (p. ej. FAS y CMJ el mismo dia).
--
--   Pruebas:
--     FAS  - Escala de Evaluacion de la Fatiga: 10 items de 1 a 5,
--            puntuacion total de 10 a 50.
--     CMJ  - salto con contramovimiento (altura en cm, velocidad maxima
--            o RSI-mod).
--     LPT  - perdida de velocidad ante una misma carga.
--     IMTP - fuerza isometrica maxima.
--   "variable" dice que se ha medido (p. ej. 'altura', 'rsi_mod') y
--   "unidad" en que (p. ej. 'puntos', 'cm', 'm/s', 'N').
-- ---------------------------------------------------------------------
create table medicion_fatiga (
  id_medicion bigint generated always as identity primary key,
  id_registro bigint not null
                references registro_sesion_jugador (id_registro)
                on delete cascade,
  tipo_prueba text not null
                check (tipo_prueba in ('FAS', 'CMJ', 'LPT', 'IMTP')),
  variable    text,
  valor       numeric(8,2) not null,
  unidad      text,
  -- La FAS siempre da entre 10 y 50 puntos
  check (tipo_prueba <> 'FAS' or valor between 10 and 50)
);

create index medicion_fatiga_id_registro_idx on medicion_fatiga (id_registro);
