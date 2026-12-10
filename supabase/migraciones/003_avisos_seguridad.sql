-- =====================================================================
-- 003_avisos_seguridad.sql
-- Corrige el aviso de Supabase "Signed-In Users Can Execute SECURITY
-- DEFINER Function" (lint 0029) sobre crear_equipo y unirse_a_equipo.
--
-- Que pasaba:
--   Las dos funciones son "security definer": se ejecutan con permisos
--   del propietario para poder crear la fila de entrenador_equipo (que
--   no tiene politica de insert) y para buscar el codigo de un equipo
--   que el entrenador todavia no puede ver. Eso es intencionado, pero
--   estaban en el esquema "public", que la API publica.
--
-- Que hacemos (lo que recomienda Supabase):
--   1. Movemos las funciones con permisos especiales al esquema
--      "privado", que la API NO publica.
--   2. Dejamos en "public" dos funciones con el mismo nombre, normales
--      ("security invoker": se ejecutan con los permisos de quien las
--      llama), que solo pasan la llamada a las de "privado".
--   Para la pagina no cambia nada: sigue llamando a
--   supabase.rpc('crear_equipo', ...) y supabase.rpc('unirse_a_equipo', ...).
-- =====================================================================


-- 1) Mover las funciones con permisos especiales a "privado"
alter function public.crear_equipo(text, text, text) set schema privado;
alter function public.unirse_a_equipo(text)          set schema privado;

revoke execute on function privado.crear_equipo(text, text, text) from public, anon;
revoke execute on function privado.unirse_a_equipo(text)          from public, anon;
grant  execute on function privado.crear_equipo(text, text, text) to authenticated;
grant  execute on function privado.unirse_a_equipo(text)          to authenticated;


-- 2) Funciones publicas normales que llaman a las de "privado"
create function public.crear_equipo(
  p_nombre    text,
  p_categoria text default null,
  p_temporada text default null
)
returns public.equipo
language sql
security invoker
set search_path = ''
as $$
  select * from privado.crear_equipo(p_nombre, p_categoria, p_temporada);
$$;

create function public.unirse_a_equipo(p_codigo text)
returns bigint
language sql
security invoker
set search_path = ''
as $$
  select privado.unirse_a_equipo(p_codigo);
$$;

revoke execute on function public.crear_equipo(text, text, text) from public, anon;
revoke execute on function public.unirse_a_equipo(text)          from public, anon;
grant  execute on function public.crear_equipo(text, text, text) to authenticated;
grant  execute on function public.unirse_a_equipo(text)          to authenticated;
