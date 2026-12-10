-- Snackwichteln: einmal komplett im Supabase SQL Editor ausführen.
-- Vorher in der letzten Zeile DEIN-BOSS-PASSWORT ersetzen (lang wählen, es ist der einzige Schutz der Boss-Zentrale).
--
-- Die Tabellen sind per Row Level Security komplett zu (keine Policies).
-- Die Seite kommt nur über die Funktionen unten an die Daten:
--   * der Wichtel-Code (8 Zeichen) ist der Ausweis einer Person
--   * wer wen beschenkt, verrät wichtel_reveal nur mit dem passenden Code
--   * alles mit admin_ im Namen verlangt das Boss-Passwort

set search_path = public, extensions;
create extension if not exists pgcrypto;

create table wichtel (
  id uuid primary key default gen_random_uuid(),
  code text unique not null,
  name text not null check (char_length(name) between 1 and 40),
  notes text not null default '' check (char_length(notes) <= 300),
  created_at timestamptz not null default now()
);

create table ziehung (
  giver uuid primary key references wichtel(id) on delete cascade,
  receiver uuid not null references wichtel(id) on delete cascade
);

create table settings (
  id int primary key default 1 check (id = 1),
  admin_hash text not null,
  drawn_at timestamptz
);

alter table wichtel enable row level security;
alter table ziehung enable row level security;
alter table settings enable row level security;

-- ---------- intern ----------

create function new_code() returns text
language sql volatile set search_path = public, extensions as $$
  select string_agg(substr(a, 1 + get_byte(b, i) % 31, 1), '')
  from (select 'ABCDEFGHJKMNPQRSTUVWXYZ23456789'::text a, gen_random_bytes(8) b) s, generate_series(0, 7) i
$$;

create function is_drawn() returns boolean
language sql stable security definer set search_path = public, extensions as $$
  select coalesce((select drawn_at is not null from settings where id = 1), false)
$$;

create function is_admin(pw text) returns boolean
language sql stable security definer set search_path = public, extensions as $$
  select exists (select 1 from settings where id = 1 and admin_hash = crypt(pw, admin_hash))
$$;

revoke execute on function new_code(), is_drawn(), is_admin(text) from public, anon, authenticated;

-- ---------- für alle ----------

create function wichtel_state() returns json
language sql stable security definer set search_path = public, extensions as $$
  select json_build_object(
    'drawn_at', (select drawn_at from settings where id = 1),
    'people', coalesce((select json_agg(json_build_object('id', id, 'name', name) order by created_at) from wichtel), '[]'::json)
  )
$$;

create function wichtel_join(p_name text, p_notes text) returns text
language plpgsql security definer set search_path = public, extensions as $$
declare c text;
begin
  if is_drawn() then raise exception 'schon ausgelost'; end if;
  c := new_code();
  insert into wichtel (code, name, notes) values (c, trim(p_name), coalesce(trim(p_notes), ''));
  return c;
end $$;

create function wichtel_me(p_code text) returns table (id uuid, name text, notes text)
language sql stable security definer set search_path = public, extensions as $$
  select w.id, w.name, w.notes from wichtel w where w.code = p_code
$$;

create function wichtel_update(p_code text, p_name text, p_notes text) returns void
language plpgsql security definer set search_path = public, extensions as $$
begin
  if is_drawn() then raise exception 'schon ausgelost'; end if;
  update wichtel set name = trim(p_name), notes = coalesce(trim(p_notes), '') where code = p_code;
  if not found then raise exception 'unbekannter code'; end if;
end $$;

create function wichtel_leave(p_code text) returns void
language plpgsql security definer set search_path = public, extensions as $$
begin
  if is_drawn() then raise exception 'schon ausgelost'; end if;
  delete from wichtel where code = p_code;
end $$;

create function wichtel_reveal(p_code text) returns table (name text, notes text)
language sql stable security definer set search_path = public, extensions as $$
  select r.name, r.notes
  from wichtel g join ziehung z on z.giver = g.id join wichtel r on r.id = z.receiver
  where g.code = p_code
$$;

-- ---------- nur mit Boss-Passwort ----------

create function admin_check(pw text) returns boolean
language sql stable security definer set search_path = public, extensions as $$
  select is_admin(pw)
$$;

create function admin_draw(pw text) returns void
language plpgsql security definer set search_path = public, extensions as $$
declare ids uuid[]; n int;
begin
  if not is_admin(pw) then raise exception 'falsches passwort'; end if;
  select array_agg(id order by random()) into ids from wichtel;
  n := coalesce(array_length(ids, 1), 0);
  if n < 3 then raise exception 'mindestens 3 wichtel'; end if;
  delete from ziehung where giver is not null;
  -- gemischte Reihenfolge, jede Person beschenkt die nächste im Kreis: niemand zieht sich selbst
  insert into ziehung (giver, receiver) select ids[i], ids[i % n + 1] from generate_series(1, n) i;
  update settings set drawn_at = now() where id = 1;
end $$;

create function admin_reset(pw text) returns void
language plpgsql security definer set search_path = public, extensions as $$
begin
  if not is_admin(pw) then raise exception 'falsches passwort'; end if;
  delete from ziehung where giver is not null;
  update settings set drawn_at = null where id = 1;
end $$;

create function admin_remove(pw text, p_id uuid) returns void
language plpgsql security definer set search_path = public, extensions as $$
begin
  if not is_admin(pw) then raise exception 'falsches passwort'; end if;
  delete from wichtel where id = p_id;
end $$;

-- ---------- Boss-Passwort setzen ----------
insert into settings (admin_hash) values (crypt('DEIN-BOSS-PASSWORT', gen_salt('bf')));

-- Passwort später ändern:
--   update settings set admin_hash = crypt('NEUES-PASSWORT', gen_salt('bf')) where id = 1;
-- Auslosung prüfen (muss 0 Zeilen liefern):
--   select * from ziehung where giver = receiver
--   union all select z.* from ziehung z where (select count(*) from ziehung z2 where z2.receiver = z.receiver) > 1;
