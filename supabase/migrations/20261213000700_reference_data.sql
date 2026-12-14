-- DRAFT. Non-personal reference defaults copied from the current Dart source.
-- No users, demo credentials, balances, stock, requests or calendar dates are seeded.
begin;
insert into ecoquest.waste_materials(code,name) values
  ('plastic','Plástico'),('paper','Papel'),('cardboard','Cartón'),
  ('glass','Vidrio'),('metal','Metal'),('organic','Orgánicos');
insert into ecoquest.material_groups(code,name) values
  ('plastic','Plástico'),('paper_cardboard','Papel y cartón'),
  ('glass','Vidrio'),('metal','Metal'),('organic','Orgánicos');
insert into ecoquest.material_group_members(group_code,material_code) values
  ('plastic','plastic'),('paper_cardboard','paper'),('paper_cardboard','cardboard'),
  ('glass','glass'),('metal','metal'),('organic','organic');
insert into ecoquest.collection_materials(material_code,description,points_per_kg) values
  ('plastic','Botellas y envases PET o PEAD, limpios y secos.',10),
  ('paper','Hojas, periódicos y cuadernos sin plástico ni restos de comida.',6),
  ('cardboard','Cajas y embalajes secos, desarmados y sin grasa.',5),
  ('glass','Botellas y frascos vacíos. No incluyas espejos ni cerámica.',4),
  ('metal','Latas de aluminio y acero, vacías y sin residuos peligrosos.',12);
insert into ecoquest.collection_recommendations(material_code,position,body) values
  ('plastic',0,'Vacía, enjuaga y seca los envases; compacta las botellas.'),
  ('paper',0,'Retira espirales y plásticos; protege el papel de la humedad.'),
  ('cardboard',0,'Desarma y aplana las cajas; separa las partes con grasa.'),
  ('glass',0,'Retira tapas y corchos. No rompas los envases ni mezcles vidrio cortante.'),
  ('metal',0,'Enjuaga las latas. No cortes, perfores ni incluyas aerosoles presurizados.');
insert into ecoquest.collection_recommendations(material_code,position,body)
  select m.material_code,v.position,v.body from ecoquest.collection_materials m cross join (values
    (1,'Separa el material en una bolsa o caja identificada.'),
    (2,'Ten tus residuos listos en la dirección y horario acordados.'),
    (3,'No incluyas residuos orgánicos, sanitarios ni peligrosos.')
  ) v(position,body);
insert into ecoquest.collection_sectors(name) values ('Cusco Centro'),('Wanchaq'),('San Sebastián');
insert into ecoquest.gamification_settings(motivation,validation_message) values
  ('Cada residuo que recuperas suma para un Cusco más limpio. ¡Sigue creciendo!',
   'Tus puntos se acreditan cuando el equipo verifica el material y su peso. Las actividades pendientes todavía no suman al saldo disponible.');
insert into ecoquest.points_steps(position,title,description) values
  (1,'Recicla tus residuos','Separa los materiales y solicita una recolección.'),
  (2,'Espera la verificación','El equipo confirma el material y el peso real.'),
  (3,'Recibe tus puntos','La actividad validada suma EcoPuntos a tu saldo.');
insert into ecoquest.gamification_levels(name,minimum_points) values
  ('Semilla Verde',0),('Brote Sostenible',100),('Guardián del Cusco',500);
insert into ecoquest.reward_categories(name) values
  ('Accesorios sostenibles'),('Reciclaje en casa'),('Naturaleza');

do $seed$
declare doc jsonb := $guide_defaults${
    "educationTitle":  "Pequeñas acciones, grandes cambios",
    "educationDescription":  "Aprende a separar tus residuos y dales una nueva vida. Juntos construimos un Cusco más limpio y sostenible.",
    "categories":  [
                       {
                           "material":  "plastic",
                           "name":  "Plástico",
                           "summary":  "Botellas y envases plásticos",
                           "description":  "Los plásticos pueden transformarse en nuevos productos. Separa los envases limpios y secos según su tipo para facilitar su reciclaje.",
                           "accepted":  [
                                            {
                                                "name":  "Botellas de bebidas",
                                                "description":  "Botellas de agua, gaseosas y otras bebidas, vacías y sin restos de líquido.",
                                                "classification":  "PET 1"
                                            },
                                            {
                                                "name":  "Envases de limpieza",
                                                "description":  "Envases de detergente, champú y productos de higiene doméstica, vacíos y enjuagados.",
                                                "classification":  "PEAD 2"
                                            }
                                        ],
                           "warnings":  [
                                            "No incluyas envases de pesticidas, medicamentos ni residuos sanitarios.",
                                            "Las bolsas, envolturas y tecnopor requieren recepción específica."
                                        ]
                       },
                       {
                           "material":  "paper",
                           "name":  "Papel",
                           "summary":  "Hojas, periódicos y cuadernos",
                           "description":  "El papel limpio y seco puede convertirse en nuevas fibras. Sepáralo de la humedad y de los restos de comida para recuperarlo.",
                           "accepted":  [
                                            {
                                                "name":  "Hojas y cuadernos",
                                                "description":  "Hojas de oficina y cuadernos sin espirales ni cubiertas plásticas.",
                                                "classification":  ""
                                            },
                                            {
                                                "name":  "Periódicos y sobres",
                                                "description":  "Papel de periódico y sobres sin ventanas plásticas.",
                                                "classification":  ""
                                            }
                                        ],
                           "warnings":  [
                                            "No incluyas papel higiénico, servilletas usadas ni papel con grasa.",
                                            "Separa recibos térmicos y papel plastificado."
                                        ]
                       },
                       {
                           "material":  "cardboard",
                           "name":  "Cartón",
                           "summary":  "Cajas y embalajes limpios",
                           "description":  "Las cajas de cartón pueden volver a ser materia prima cuando están secas y sin restos de alimentos. Desármalas para aprovechar mejor el espacio.",
                           "accepted":  [
                                            {
                                                "name":  "Cajas de embalaje",
                                                "description":  "Cartón corrugado limpio, aplanado y sin cintas plásticas.",
                                                "classification":  ""
                                            },
                                            {
                                                "name":  "Cajas y tubos de cartón",
                                                "description":  "Cajas de cereales y tubos sin recubrimientos ni residuos.",
                                                "classification":  ""
                                            }
                                        ],
                           "warnings":  [
                                            "Separa las partes manchadas con grasa o comida.",
                                            "Los envases multicapa de bebidas requieren recepción específica."
                                        ]
                       },
                       {
                           "material":  "glass",
                           "name":  "Vidrio",
                           "summary":  "Botellas y frascos de vidrio",
                           "description":  "Las botellas y frascos de vidrio pueden recuperarse como materia prima. Entrégalos vacíos, sin tapas y separados de otros objetos.",
                           "accepted":  [
                                            {
                                                "name":  "Botellas de vidrio",
                                                "description":  "Botellas de bebidas vacías, enjuagadas y sin corchos.",
                                                "classification":  ""
                                            },
                                            {
                                                "name":  "Frascos de conservas",
                                                "description":  "Frascos de mermeladas y alimentos, sin restos de comida ni tapas.",
                                                "classification":  ""
                                            }
                                        ],
                           "warnings":  [
                                            "No mezcles cerámica, espejos, ventanas ni vidrio resistente al calor.",
                                            "Los focos y fluorescentes necesitan una gestión especial.",
                                            "Consulta antes de llevar vidrio roto y evita manipular bordes cortantes."
                                        ]
                       },
                       {
                           "material":  "metal",
                           "name":  "Metal",
                           "summary":  "Latas de aluminio y acero",
                           "description":  "El aluminio y el acero de los envases pueden recuperarse. Separa las latas limpias y secas para facilitar su aprovechamiento.",
                           "accepted":  [
                                            {
                                                "name":  "Latas de aluminio",
                                                "description":  "Latas de bebidas vacías y enjuagadas.",
                                                "classification":  "Aluminio"
                                            },
                                            {
                                                "name":  "Latas de conservas",
                                                "description":  "Envases de acero sin restos de alimentos. Evita tocar bordes afilados.",
                                                "classification":  "Acero"
                                            }
                                        ],
                           "warnings":  [
                                            "No incluyas pilas, baterías ni envases con sustancias peligrosas.",
                                            "Los aerosoles y recipientes presurizados requieren recepción específica; no los perfores."
                                        ]
                       }
                   ]
}$guide_defaults$::jsonb; c jsonb;
begin
  insert into ecoquest.guide_education(title,description) values(doc->>'educationTitle',doc->>'educationDescription');
  for c in select value from jsonb_array_elements(doc->'categories') loop
    insert into ecoquest.guide_categories(material_code,name,summary,description)
      values(c->>'material',c->>'name',c->>'summary',c->>'description');
    insert into ecoquest.guide_accepted_waste(material_code,position,name,description,classification)
      select c->>'material',(v.n-1)::integer,v.item->>'name',v.item->>'description',coalesce(v.item->>'classification','')
      from jsonb_array_elements(c->'accepted') with ordinality v(item,n);
    insert into ecoquest.guide_warnings(material_code,position,body)
      select c->>'material',(v.n-1)::integer,v.body from jsonb_array_elements_text(c->'warnings') with ordinality v(body,n);
  end loop;
end $seed$;
commit;
