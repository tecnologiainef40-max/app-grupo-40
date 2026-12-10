-- =====================================================================
-- 004_permisos_tablas.sql
-- Da a los usuarios con sesion iniciada permiso para usar las tablas.
--
-- Por que hace falta:
--   En PostgreSQL hay DOS capas de seguridad, y hay que pasar las dos:
--     1. Permisos de TABLA (GRANT): "este rol puede leer / escribir en
--        esta tabla". Si no lo tiene, error "permission denied".
--     2. Politicas RLS (002): "de esa tabla, que FILAS puede ver o tocar".
--   Los proyectos nuevos de Supabase ya no dan permisos de tabla
--   automaticamente, asi que "authenticated" no podia hacer nada aunque
--   las politicas se lo permitieran.
--
-- Que hacemos:
--   * authenticated (con sesion): puede leer, crear, modificar y borrar
--     en todas las tablas. Las politicas RLS siguen decidiendo QUE filas
--     (solo las de sus equipos, su perfil, la biblioteca comun...).
--   * anon (sin sesion): no recibe nada; sigue sin poder ver datos.
--   * Quitamos TRUNCATE (vaciar una tabla entera de golpe) a los dos
--     roles: TRUNCATE no respeta RLS y la app no lo necesita.
-- =====================================================================

grant select, insert, update, delete
  on all tables in schema public
  to authenticated;

revoke truncate
  on all tables in schema public
  from anon, authenticated;
