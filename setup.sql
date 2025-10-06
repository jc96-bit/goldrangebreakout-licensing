-- Schema for licensing
create extension if not exists pgcrypto; -- for gen_random_uuid()

create table if not exists public.users (
  id uuid primary key default gen_random_uuid(),
  email text unique,
  created_at timestamptz default now()
);

create table if not exists public.products (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  sku text unique not null,
  created_at timestamptz default now()
);

create table if not exists public.licenses (
  id uuid primary key default gen_random_uuid(),
  product_id uuid not null references public.products(id) on delete cascade,
  purchaser_email text,
  license_key text unique not null,
  status text not null default 'active', -- active | revoked | expired
  max_accounts int not null default 1,
  expires_at timestamptz,
  created_at timestamptz default now()
);

create table if not exists public.activations (
  id uuid primary key default gen_random_uuid(),
  license_id uuid not null references public.licenses(id) on delete cascade,
  product_id uuid not null references public.products(id) on delete cascade,
  account_number text not null,
  hwid_hash text, -- optional; if set, API requires exact match from EA
  created_at timestamptz default now(),
  unique (license_id, account_number)
);
