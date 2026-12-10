-- =====================================================================
-- 002_seguridad.sql
-- Activa RLS (Row Level Security, "seguridad por filas") en todas las
-- tablas y crea las politicas iniciales.
--
-- Como funciona:
--   * Con RLS activado, una tabla NO deja leer ni escribir nada salvo lo
--     que permita expresamente alguna politica.
--   * La pagina usa la publishable key. Quien no ha iniciado sesion
--     tiene el rol "anon"; quien ha iniciado sesion, el rol "authenticated".
--
-- Politica inicial (sencilla, para empezar):
--   * anon (visitante sin sesion): no puede hacer NADA.
--   * authenticated (entrenador con sesion iniciada): puede leer, crear,
--     modificar y borrar en todas las tablas.
--
-- Limitacion conocida: el modelo todavia no relaciona usuarios con
-- equipos, asi que cualquier usuario con sesion ve todos los equipos.
-- Por eso conviene desactivar el registro publico de usuarios en
-- Supabase (Authentication > Sign In / Providers) y crear a mano las
-- cuentas de los entrenadores.
-- =====================================================================


-- Para cada una de las 14 tablas:
--   1) se activa RLS;
--   2) se crean las politicas: un usuario con sesion iniciada puede
--      hacerlo todo.
--    Se escribe una politica por operacion (select, insert, update,
--    delete) para que sea facil endurecer cada una por separado.
--    "(select auth.uid()) is not null" = "hay un usuario identificado".
do $$
declare
  t text;
begin
  foreach t in array array[
    'equipo', 'posicion', 'jugador', 'lesion',
    'microciclo_planificacion', 'sesion_de_entrenamiento',
    'tarea_de_entrenamiento', 'ejercicio_de_entrenamiento',
    'ejercicio_pista', 'ejercicio_gimnasio',
    'sesion_tarea', 'tarea_posicion', 'tarea_ejercicio',
    'registro_sesion_jugador'
  ]
  loop
    execute format('alter table %I enable row level security', t);

    execute format(
      'create policy "leer con sesion" on %I for select to authenticated
         using ((select auth.uid()) is not null)', t);
    execute format(
      'create policy "crear con sesion" on %I for insert to authenticated
         with check ((select auth.uid()) is not null)', t);
    execute format(
      'create policy "modificar con sesion" on %I for update to authenticated
         using ((select auth.uid()) is not null)
         with check ((select auth.uid()) is not null)', t);
    execute format(
      'create policy "borrar con sesion" on %I for delete to authenticated
         using ((select auth.uid()) is not null)', t);
  end loop;
end
$$;
