-- =====================================================================
--  ROADTRIP — signe de vie quotidien (évite la mise en pause de Supabase)
--  À coller dans : Supabase > SQL Editor > New query > Run
-- =====================================================================

-- Signe de vie : appelé chaque jour par GitHub Actions pour que Supabase ne mette pas le projet en pause.
-- Il note seulement l'heure de l'appel (visible dans Administration > État de l'installation).
create or replace function public.keepalive()
returns text language plpgsql security definer set search_path = public as $$
begin
  insert into public.app_events (kind, at, ok, detail)
  values ('keepalive', now(), true, 'Signe de vie reçu')
  on conflict (kind) do update set at = excluded.at, ok = true, detail = excluded.detail;
  return 'ok';
end;
$$;
revoke all on function public.keepalive() from public;
grant execute on function public.keepalive() to anon, authenticated;
