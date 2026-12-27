-- Atualizacao v8 (viagens: meio de transporte): cole no Supabase (SQL Editor) e clique em Run
-- Pode rodar de novo sem problema.
alter table trips add column if not exists transport text;
alter table trips drop constraint if exists trips_transport_check;
alter table trips add constraint trips_transport_check check (transport is null or transport in ('aviao', 'onibus', 'moto', 'carro'));
