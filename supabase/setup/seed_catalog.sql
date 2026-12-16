-- Catálogo fictício, o mesmo que hoje vem embutido no app
-- (lib/features/catalog/data/seed_catalog.dart), com os mesmos ids.
--
-- As fotos continuam no app (assets/catalog/...) até o M5 (decisão 6).
-- Até o M5 o catálogo real entra por SQL como este ou pelo Table Editor.
-- Rodar de novo é seguro: não duplica nem desfaz alterações.

insert into public.categories (id, name, sort_order) values
  ('c0000000-0000-4000-8000-000000000001', 'Bebidas', 1),
  ('c0000000-0000-4000-8000-000000000002', 'Mercearia', 2),
  ('c0000000-0000-4000-8000-000000000003', 'Limpeza', 3)
on conflict (id) do nothing;

insert into public.products
  (id, category_id, code, name, description, units_per_pack, unit_price_cents, image_path)
values
  ('d0000000-0000-4000-8000-000000000001', 'c0000000-0000-4000-8000-000000000001',
   '010001', 'Água mineral 500 ml', 'Sem gás', 12, 149, 'assets/catalog/agua.jpg'),
  ('d0000000-0000-4000-8000-000000000002', 'c0000000-0000-4000-8000-000000000001',
   '010002', 'Água mineral 1,5 L', 'Sem gás', 6, 299, 'assets/catalog/agua.jpg'),
  ('d0000000-0000-4000-8000-000000000003', 'c0000000-0000-4000-8000-000000000001',
   '010015', 'Suco de laranja 1 L', 'Pronto para beber', 12, 849, 'assets/catalog/suco.jpg'),
  ('d0000000-0000-4000-8000-000000000004', 'c0000000-0000-4000-8000-000000000001',
   '010016', 'Néctar de laranja 200 ml', 'Caixinha', 24, 179, 'assets/catalog/suco.jpg'),
  ('d0000000-0000-4000-8000-000000000005', 'c0000000-0000-4000-8000-000000000002',
   '020003', 'Arroz branco 5 kg', 'Tipo 1, longo fino', 6, 2790, 'assets/catalog/arroz.jpg'),
  ('d0000000-0000-4000-8000-000000000006', 'c0000000-0000-4000-8000-000000000002',
   '020004', 'Arroz branco 1 kg', 'Tipo 1, longo fino', 12, 649, 'assets/catalog/arroz.jpg'),
  ('d0000000-0000-4000-8000-000000000007', 'c0000000-0000-4000-8000-000000000002',
   '020021', 'Feijão carioca 1 kg', 'Tipo 1', 12, 829, 'assets/catalog/feijao.jpg'),
  ('d0000000-0000-4000-8000-000000000008', 'c0000000-0000-4000-8000-000000000002',
   '020040', 'Café torrado e moído 500 g', 'Tradicional', 12, 2149, 'assets/catalog/cafe.jpg'),
  ('d0000000-0000-4000-8000-000000000009', 'c0000000-0000-4000-8000-000000000002',
   '020055', 'Sal refinado 1 kg', 'Iodado', 24, 289, null),
  ('d0000000-0000-4000-8000-000000000010', 'c0000000-0000-4000-8000-000000000003',
   '030002', 'Detergente líquido 500 ml', 'Neutro', 24, 259, 'assets/catalog/limpeza.jpg'),
  ('d0000000-0000-4000-8000-000000000011', 'c0000000-0000-4000-8000-000000000003',
   '030010', 'Água sanitária 1 L', 'Uso geral', 12, 399, 'assets/catalog/limpeza.jpg'),
  ('d0000000-0000-4000-8000-000000000012', 'c0000000-0000-4000-8000-000000000003',
   '030018', 'Amaciante 2 L', 'Perfume suave', 6, 1190, 'assets/catalog/limpeza.jpg')
on conflict (id) do nothing;

select c.name as categoria, p.code, p.name, p.units_per_pack, p.unit_price_cents
from public.products p
join public.categories c on c.id = p.category_id
order by c.sort_order, p.code;
