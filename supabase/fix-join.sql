-- =====================================================================
--  ROADTRIP — saisie des codes plus tolérante et messages plus clairs
--  À coller dans : Supabase > SQL Editor > New query > Run
-- =====================================================================

-- Code ADM- : membre du groupe avec les droits d'administration
-- Le code est lu avec tolérance : minuscules, espaces, tiret oublié, O tapé à la place de 0, I ou L à la place de 1.
create or replace function public.normalize_code(p_code text)
returns text language plpgsql immutable as $$
declare
  c text := upper(regexp_replace(coalesce(p_code, ''), '[^A-Za-z0-9]', '', 'g'));
  prefix text;
begin
  if length(c) < 4 then return c; end if;
  prefix := translate(left(c, 3), '0', 'O');           -- V0Y -> VOY
  return prefix || '-' || translate(substr(c, 4), 'OIL', '011');
end;
$$;

create or replace function public.join_group(p_code text, p_name text)
returns text language plpgsql security definer set search_path = public as $$
declare
  v_code    text := public.normalize_code(p_code);
  v_role    text;
  v_admin   boolean := false;
  v_member  public.members%rowtype;
begin
  if auth.uid() is null then
    raise exception 'Session absente, recharge la page.';
  end if;
  if coalesce(trim(p_name), '') = '' then
    raise exception 'Indique ton prénom.';
  end if;
  select role into v_role from public.invite_codes where code = v_code;
  if v_role is null then
    raise exception 'Code % inconnu. Vérifie-le auprès de l''organisateur : il a peut-être été changé dans Administration > Codes.', v_code;
  end if;
  select * into v_member from public.members where id = auth.uid();
  if v_member.removed_at is not null then
    raise exception 'Ton accès a été retiré par l''administrateur.';
  end if;
  -- Protection : un administrateur ne perd pas ses droits en testant un autre code sur le même téléphone
  if v_member.is_admin and v_role <> 'admin' then
    raise exception 'Ce téléphone est déjà inscrit comme administrateur. Pour tester un autre code, utilise un autre navigateur ou fais d''abord « Se déconnecter ».';
  end if;
  if v_role = 'admin' then
    v_admin := true;
    v_role := 'groupe';
  end if;
  insert into public.members (id, name, role, is_admin)
  values (auth.uid(), trim(p_name), v_role, v_admin)
  on conflict (id) do update
    set name = excluded.name, role = excluded.role, is_admin = public.members.is_admin or excluded.is_admin;
  return case when v_admin then 'admin' else v_role end;
end;
$$;
revoke all on function public.join_group(text, text) from public, anon;
grant execute on function public.join_group(text, text) to authenticated;
