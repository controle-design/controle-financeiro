-- Atualizacao v7 (desafios): cole no Supabase (SQL Editor) e clique em Run
-- Precisa do schema.sql e dos v3 a v6 ja rodados.

create table if not exists challenges (
  id uuid primary key default gen_random_uuid(),
  household_id uuid not null references households on delete cascade,
  user_id uuid not null default auth.uid(),          -- dono do desafio (so ele marca os numeros)
  owner_name text,
  name text not null,
  model text not null check (model in ('numeros', 'base', 'fixo', 'meta')),
  max_n int,                                         -- numeros e base: vai de 1 ate N
  base numeric(12,2),                                -- base: valor base x numero
  amount numeric(12,2),                              -- fixo: valor de cada vez / meta: total
  period text check (period in ('dia', 'sem', 'mes')),  -- fixo: dia, semana ou mes / numeros e base: unidade do ritmo
  slots int,                                         -- fixo: quantas vezes / meta: quantos meses
  months numeric(6,2),                               -- duracao prevista em meses
  start_date date not null default current_date,
  created_at timestamptz default now(),
  constraint ch_limits check (
    char_length(name) <= 100
    and (max_n is null or max_n between 5 and 365)
    and (slots is null or slots between 1 and 365)
    and (base is null or (base > 0 and base <= 100000))
    and (amount is null or (amount > 0 and amount <= 99999999))
    and (months is null or months between 0.1 and 120)
  )
);

create table if not exists challenge_marks (
  challenge_id uuid not null references challenges on delete cascade,
  household_id uuid not null references households on delete cascade,
  slot int not null check (slot between 1 and 365),
  amount numeric(12,2) not null check (amount >= 0),
  created_at timestamptz default now(),
  primary key (challenge_id, slot)
);
create index if not exists challenge_marks_hh on challenge_marks (household_id);

alter table challenges enable row level security;
alter table challenge_marks enable row level security;

-- a familia inteira ve; so o dono cria, muda e apaga
drop policy if exists ch_sel on challenges;
create policy ch_sel on challenges for select using (is_member(household_id));
drop policy if exists ch_ins on challenges;
create policy ch_ins on challenges for insert with check (is_member(household_id) and user_id = auth.uid());
drop policy if exists ch_upd on challenges;
create policy ch_upd on challenges for update using (is_member(household_id) and user_id = auth.uid()) with check (is_member(household_id) and user_id = auth.uid());
drop policy if exists ch_del on challenges;
create policy ch_del on challenges for delete using (is_member(household_id) and user_id = auth.uid());

drop policy if exists cm_sel on challenge_marks;
create policy cm_sel on challenge_marks for select using (is_member(household_id));
drop policy if exists cm_ins on challenge_marks;
create policy cm_ins on challenge_marks for insert with check (
  is_member(household_id) and exists (select 1 from challenges c where c.id = challenge_id and c.user_id = auth.uid() and c.household_id = challenge_marks.household_id)
);
drop policy if exists cm_upd on challenge_marks;
create policy cm_upd on challenge_marks for update using (
  is_member(household_id) and exists (select 1 from challenges c where c.id = challenge_id and c.user_id = auth.uid())
) with check (
  is_member(household_id) and exists (select 1 from challenges c where c.id = challenge_id and c.user_id = auth.uid() and c.household_id = challenge_marks.household_id)
);
drop policy if exists cm_del on challenge_marks;
create policy cm_del on challenge_marks for delete using (
  is_member(household_id) and exists (select 1 from challenges c where c.id = challenge_id and c.user_id = auth.uid())
);

grant select, insert, update, delete on challenges, challenge_marks to authenticated;
revoke all on challenges, challenge_marks from anon;

-- se voce ja tinha rodado a primeira versao do v7, estas linhas atualizam as regras (pode rodar de novo sem problema)
alter table challenges drop constraint if exists challenges_period_check;
alter table challenges add constraint challenges_period_check check (period in ('dia', 'sem', 'mes'));
alter table challenges drop constraint if exists ch_limits;
alter table challenges add constraint ch_limits check (
  char_length(name) <= 100
  and (max_n is null or max_n between 5 and 365)
  and (slots is null or slots between 1 and 365)
  and (base is null or (base > 0 and base <= 100000))
  and (amount is null or (amount > 0 and amount <= 99999999))
  and (months is null or months between 0.1 and 120)
);


-- ===== v7b: desafio INDIVIDUAL ou DA CASA (os dois marcam juntos) - pode rodar de novo sem problema =====
alter table challenges add column if not exists scope text not null default 'ind';
alter table challenges drop constraint if exists challenges_scope_check;
alter table challenges add constraint challenges_scope_check check (scope in ('ind', 'casa'));
alter table challenge_marks add column if not exists user_id uuid default auth.uid();
alter table challenge_marks add column if not exists marked_by text;

-- individual: so o dono marca. da casa: qualquer pessoa da familia marca e desmarca.
drop policy if exists cm_ins on challenge_marks;
create policy cm_ins on challenge_marks for insert with check (
  is_member(household_id) and user_id = auth.uid()
  and exists (select 1 from challenges c where c.id = challenge_id and c.household_id = challenge_marks.household_id and (c.user_id = auth.uid() or c.scope = 'casa'))
);
drop policy if exists cm_upd on challenge_marks;
create policy cm_upd on challenge_marks for update using (
  is_member(household_id) and exists (select 1 from challenges c where c.id = challenge_id and (c.user_id = auth.uid() or c.scope = 'casa'))
) with check (
  is_member(household_id) and exists (select 1 from challenges c where c.id = challenge_id and c.household_id = challenge_marks.household_id and (c.user_id = auth.uid() or c.scope = 'casa'))
);
drop policy if exists cm_del on challenge_marks;
create policy cm_del on challenge_marks for delete using (
  is_member(household_id) and exists (select 1 from challenges c where c.id = challenge_id and (c.user_id = auth.uid() or c.scope = 'casa'))
);
