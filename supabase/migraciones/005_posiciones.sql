-- =====================================================================
-- 005_posiciones.sql
-- Posiciones de voleibol fijas y sin "descripcion del rol".
-- Aprobada por el grupo.
--
-- 1. Borra la columna descripcion_rol: ya no se usa (estaba vacia).
--    En el diagrama hay que quitar Descripcion_Rol de POSICION.
-- 2. Regla CHECK: nombre_posicion solo admite las 5 posiciones.
-- 3. Crea las 5 posiciones para que esten listas al anadir jugadores.
--    "on conflict do nothing": si alguna ya existe, no da error.
-- =====================================================================

alter table posicion drop column descripcion_rol;

alter table posicion
  add constraint posicion_nombre_posicion_check
  check (nombre_posicion in ('Central', 'Receptor', 'Líbero', 'Opuesto', 'Colocador'));

insert into posicion (nombre_posicion)
values ('Central'), ('Receptor'), ('Líbero'), ('Opuesto'), ('Colocador')
on conflict (nombre_posicion) do nothing;
