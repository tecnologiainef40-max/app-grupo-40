-- =====================================================================
-- 002_seguridad.sql
-- Activa RLS (Row Level Security, "seguridad por filas") en todas las
-- tablas y crea las politicas.
--
-- Como funciona:
--   * Con RLS activado, una tabla NO deja leer ni escribir nada salvo lo
--     que permita expresamente alguna politica.
--   * La pagina usa la publishable key. Quien no ha iniciado sesion tiene
--     el rol "anon"; quien ha iniciado sesion, el rol "authenticated".
--   * Ninguna politica es para "anon": sin sesion no se ve nada.
--
-- Idea general: CADA ENTRENADOR SOLO VE LOS DATOS DE SUS EQUIPOS.
--   0. El usuario inicia sesion y rellena su perfil (tabla entrenador).
--   1. Un entrenador crea un equipo con crear_equipo(...). Queda como
--      entrenador de ese equipo y el equipo recibe un codigo_acceso.
--   2. Comparte el codigo con los otros entrenadores del equipo.
--   3. Cada uno lo introduce con unirse_a_equipo('CODIGO') y desde ese
--      momento ve y edita los datos de ese equipo (y solo de ese).
--
-- Perfil del entrenador: cada uno edita el suyo y ve el de los
--   entrenadores de sus equipos.
-- Datos de un equipo (protegidos por equipo):
--   equipo, entrenador_equipo, jugador, lesion, microciclo_planificacion,
--   sesion_de_entrenamiento, sesion_tarea, registro_sesion_jugador,
--   medicion_fatiga.
-- Biblioteca comun (compartida por todos los entrenadores con sesion):
--   posicion, tarea_de_entrenamiento, tarea_posicion,
--   ejercicio_de_entrenamiento, ejercicio_pista, ejercicio_gimnasio,
--   tarea_ejercicio. En el diagrama no pertenecen a ningun equipo.
-- =====================================================================


-- ---------------------------------------------------------------------
-- 1) Activar RLS en las 17 tablas
-- ---------------------------------------------------------------------
alter table equipo                     enable row level security;
alter table entrenador                 enable row level security;
alter table entrenador_equipo          enable row level security;
alter table posicion                   enable row level security;
alter table jugador                    enable row level security;
alter table lesion                     enable row level security;
alter table microciclo_planificacion   enable row level security;
alter table sesion_de_entrenamiento    enable row level security;
alter table tarea_de_entrenamiento     enable row level security;
alter table ejercicio_de_entrenamiento enable row level security;
alter table ejercicio_pista            enable row level security;
alter table ejercicio_gimnasio         enable row level security;
alter table sesion_tarea               enable row level security;
alter table tarea_posicion             enable row level security;
alter table tarea_ejercicio            enable row level security;
alter table registro_sesion_jugador    enable row level security;
alter table medicion_fatiga            enable row level security;


-- ---------------------------------------------------------------------
-- 2) Funcion de ayuda: ¿el usuario actual es entrenador de este equipo?
--    Va en un esquema "privado" que la API de Supabase no publica, asi
--    que no se puede llamar desde la pagina; solo la usan las politicas.
--    "security definer" = se ejecuta con permisos del propietario, para
--    poder mirar entrenador_equipo sin chocar con su propia politica.
-- ---------------------------------------------------------------------
create schema privado;
grant usage on schema privado to authenticated;

create function privado.es_entrenador_de(p_id_equipo bigint)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.entrenador_equipo
    where id_equipo  = p_id_equipo
      and id_usuario = (select auth.uid())
  );
$$;

revoke execute on function privado.es_entrenador_de(bigint) from public;
grant  execute on function privado.es_entrenador_de(bigint) to authenticated;


-- ---------------------------------------------------------------------
-- 3) Funciones que la pagina SI puede llamar (supabase.rpc(...))
-- ---------------------------------------------------------------------

-- crear_equipo: crea el equipo y apunta a quien lo crea como entrenador.
-- Devuelve el equipo creado, incluido su codigo_acceso.
create function public.crear_equipo(
  p_nombre    text,
  p_categoria text default null,
  p_temporada text default null
)
returns public.equipo
language plpgsql
security definer
set search_path = ''
as $$
declare
  nuevo public.equipo;
begin
  if (select auth.uid()) is null then
    raise exception 'Tienes que iniciar sesion';
  end if;

  if not exists (select 1 from public.entrenador
                 where id_usuario = (select auth.uid())) then
    raise exception 'Primero completa tu perfil de entrenador';
  end if;

  insert into public.equipo (nombre, categoria, temporada)
  values (p_nombre, p_categoria, p_temporada)
  returning * into nuevo;

  insert into public.entrenador_equipo (id_usuario, id_equipo)
  values ((select auth.uid()), nuevo.id_equipo);

  return nuevo;
end;
$$;

-- unirse_a_equipo: si el codigo existe, apunta al usuario como
-- entrenador de ese equipo. Devuelve el id del equipo.
create function public.unirse_a_equipo(p_codigo text)
returns bigint
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_id_equipo bigint;
begin
  if (select auth.uid()) is null then
    raise exception 'Tienes que iniciar sesion';
  end if;

  if not exists (select 1 from public.entrenador
                 where id_usuario = (select auth.uid())) then
    raise exception 'Primero completa tu perfil de entrenador';
  end if;

  select id_equipo into v_id_equipo
  from public.equipo
  where codigo_acceso = upper(trim(p_codigo));

  if v_id_equipo is null then
    raise exception 'Codigo de equipo no valido';
  end if;

  insert into public.entrenador_equipo (id_usuario, id_equipo)
  values ((select auth.uid()), v_id_equipo)
  on conflict do nothing;   -- si ya era entrenador, no pasa nada

  return v_id_equipo;
end;
$$;

-- Solo los usuarios con sesion pueden llamarlas (anon no).
revoke execute on function public.crear_equipo(text, text, text) from public, anon;
revoke execute on function public.unirse_a_equipo(text)          from public, anon;
grant  execute on function public.crear_equipo(text, text, text) to authenticated;
grant  execute on function public.unirse_a_equipo(text)          to authenticated;


-- ---------------------------------------------------------------------
-- 4) Politicas de los datos de cada equipo
--    "for all" = la misma regla para leer, crear, modificar y borrar.
--    using       -> que filas puede ver / modificar / borrar
--    with check  -> que filas puede crear o dejar tras modificar
-- ---------------------------------------------------------------------

-- ENTRENADOR: cada uno crea, modifica y borra solo su perfil, y puede
-- ver el suyo y el de los entrenadores de sus equipos.
create policy "entrenador ve su perfil y el de sus companeros" on entrenador
  for select to authenticated
  using (
    id_usuario = (select auth.uid())
    or exists (
      select 1 from entrenador_equipo ee
      where ee.id_usuario = entrenador.id_usuario
        and privado.es_entrenador_de(ee.id_equipo)));
create policy "entrenador crea su perfil" on entrenador
  for insert to authenticated
  with check (id_usuario = (select auth.uid()));
create policy "entrenador modifica su perfil" on entrenador
  for update to authenticated
  using (id_usuario = (select auth.uid()))
  with check (id_usuario = (select auth.uid()));
create policy "entrenador borra su perfil" on entrenador
  for delete to authenticated
  using (id_usuario = (select auth.uid()));

-- EQUIPO: ve, modifica y borra solo sus equipos.
-- No hay politica de insert: los equipos se crean con crear_equipo().
create policy "entrenador ve su equipo" on equipo
  for select to authenticated
  using (privado.es_entrenador_de(id_equipo));
create policy "entrenador modifica su equipo" on equipo
  for update to authenticated
  using (privado.es_entrenador_de(id_equipo))
  with check (privado.es_entrenador_de(id_equipo));
create policy "entrenador borra su equipo" on equipo
  for delete to authenticated
  using (privado.es_entrenador_de(id_equipo));

-- ENTRENADOR_EQUIPO: ve quien entrena sus equipos y puede salirse.
-- No hay politica de insert: se entra con crear_equipo() o unirse_a_equipo().
create policy "entrenador ve los entrenadores de su equipo" on entrenador_equipo
  for select to authenticated
  using (privado.es_entrenador_de(id_equipo));
create policy "entrenador se sale de un equipo" on entrenador_equipo
  for delete to authenticated
  using (id_usuario = (select auth.uid()));

-- JUGADOR y MICROCICLO: tienen id_equipo directamente.
create policy "datos de su equipo" on jugador
  for all to authenticated
  using (privado.es_entrenador_de(id_equipo))
  with check (privado.es_entrenador_de(id_equipo));

create policy "datos de su equipo" on microciclo_planificacion
  for all to authenticated
  using (privado.es_entrenador_de(id_equipo))
  with check (privado.es_entrenador_de(id_equipo));

-- LESION: el equipo se averigua a traves del jugador.
create policy "datos de su equipo" on lesion
  for all to authenticated
  using (exists (
    select 1 from jugador j
    where j.dni_jugador = lesion.dni_jugador
      and privado.es_entrenador_de(j.id_equipo)))
  with check (exists (
    select 1 from jugador j
    where j.dni_jugador = lesion.dni_jugador
      and privado.es_entrenador_de(j.id_equipo)));

-- SESION: el equipo se averigua a traves del microciclo.
create policy "datos de su equipo" on sesion_de_entrenamiento
  for all to authenticated
  using (exists (
    select 1 from microciclo_planificacion m
    where m.id_microciclo = sesion_de_entrenamiento.id_microciclo
      and privado.es_entrenador_de(m.id_equipo)))
  with check (exists (
    select 1 from microciclo_planificacion m
    where m.id_microciclo = sesion_de_entrenamiento.id_microciclo
      and privado.es_entrenador_de(m.id_equipo)));

-- SESION_TAREA: a traves de sesion -> microciclo.
create policy "datos de su equipo" on sesion_tarea
  for all to authenticated
  using (exists (
    select 1
    from sesion_de_entrenamiento s
    join microciclo_planificacion m on m.id_microciclo = s.id_microciclo
    where s.id_sesion = sesion_tarea.id_sesion
      and privado.es_entrenador_de(m.id_equipo)))
  with check (exists (
    select 1
    from sesion_de_entrenamiento s
    join microciclo_planificacion m on m.id_microciclo = s.id_microciclo
    where s.id_sesion = sesion_tarea.id_sesion
      and privado.es_entrenador_de(m.id_equipo)));

-- REGISTRO_SESION_JUGADOR: el jugador Y la sesion tienen que ser de un
-- equipo del entrenador (asi no se apunta un jugador a la sesion de
-- otro equipo).
create policy "datos de su equipo" on registro_sesion_jugador
  for all to authenticated
  using (exists (
    select 1 from jugador j
    where j.dni_jugador = registro_sesion_jugador.dni_jugador
      and privado.es_entrenador_de(j.id_equipo)))
  with check (
    exists (
      select 1 from jugador j
      where j.dni_jugador = registro_sesion_jugador.dni_jugador
        and privado.es_entrenador_de(j.id_equipo))
    and exists (
      select 1
      from sesion_de_entrenamiento s
      join microciclo_planificacion m on m.id_microciclo = s.id_microciclo
      where s.id_sesion = registro_sesion_jugador.id_sesion
        and privado.es_entrenador_de(m.id_equipo)));


-- MEDICION_FATIGA: a traves de registro -> jugador.
create policy "datos de su equipo" on medicion_fatiga
  for all to authenticated
  using (exists (
    select 1
    from registro_sesion_jugador r
    join jugador j on j.dni_jugador = r.dni_jugador
    where r.id_registro = medicion_fatiga.id_registro
      and privado.es_entrenador_de(j.id_equipo)))
  with check (exists (
    select 1
    from registro_sesion_jugador r
    join jugador j on j.dni_jugador = r.dni_jugador
    where r.id_registro = medicion_fatiga.id_registro
      and privado.es_entrenador_de(j.id_equipo)));


-- ---------------------------------------------------------------------
-- 5) Politicas de la biblioteca comun
--    Cualquier entrenador con sesion puede leer y editar posiciones,
--    tareas y ejercicios. (Las tareas y ejercicios que ya se usan no se
--    pueden borrar: lo impide el ON DELETE RESTRICT de 001.)
-- ---------------------------------------------------------------------
create policy "biblioteca comun" on posicion
  for all to authenticated
  using ((select auth.uid()) is not null)
  with check ((select auth.uid()) is not null);

create policy "biblioteca comun" on tarea_de_entrenamiento
  for all to authenticated
  using ((select auth.uid()) is not null)
  with check ((select auth.uid()) is not null);

create policy "biblioteca comun" on tarea_posicion
  for all to authenticated
  using ((select auth.uid()) is not null)
  with check ((select auth.uid()) is not null);

create policy "biblioteca comun" on ejercicio_de_entrenamiento
  for all to authenticated
  using ((select auth.uid()) is not null)
  with check ((select auth.uid()) is not null);

create policy "biblioteca comun" on ejercicio_pista
  for all to authenticated
  using ((select auth.uid()) is not null)
  with check ((select auth.uid()) is not null);

create policy "biblioteca comun" on ejercicio_gimnasio
  for all to authenticated
  using ((select auth.uid()) is not null)
  with check ((select auth.uid()) is not null);

create policy "biblioteca comun" on tarea_ejercicio
  for all to authenticated
  using ((select auth.uid()) is not null)
  with check ((select auth.uid()) is not null);
