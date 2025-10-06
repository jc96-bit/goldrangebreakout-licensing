-- Insert your EA as a product
insert into public.products (name, sku)
values ('GoldRangeBreakout', 'EA-GRB-001')
on conflict (sku) do nothing;

-- Create a sample license (replace email if desired)
-- NOTE: We'll target the product we just inserted by SKU.
with prod as (
  select id from public.products where sku = 'EA-GRB-001'
)
insert into public.licenses (product_id, purchaser_email, license_key, status, max_accounts, expires_at)
select prod.id, 'buyer@example.com', 'EA-GRB-001-ABCD-1234', 'active', 1, null
from prod
on conflict do nothing;

-- Activate it for a sample account number (change to your MT5 demo account)
with lic as (
  select l.id, l.product_id
  from public.licenses l
  join public.products p on p.id = l.product_id
  where l.license_key = 'EA-GRB-001-ABCD-1234' and p.sku = 'EA-GRB-001'
)
insert into public.activations (license_id, product_id, account_number, hwid_hash)
select lic.id, lic.product_id, '12345678', null
from lic
on conflict do nothing;
