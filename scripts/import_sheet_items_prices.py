import json,re
# (sheet name, price, sheet unit, existing id or None, section, cat)
D='boh_dry';S='boh_sauce';F='boh_fresh';P='boh_proteins';Z='boh_frozen'
R=[
('Coffee grinded',35,'kg','foh_i_coffee_ground'),('Condensed Milk',7.98,'kg','foh_i_condensed_milk'),('Sea Salt Flake',14.25,'kg','foh_i_sea_salt_flake'),
('Oatly Milk',2.75,'L','foh_i_oatly_milk'),('Nestle Milk Powder',8.9,'kg','foh_i_nestle_milk_powder'),('Thicken Cream',7.2,'L','foh_i_thickened_cream'),
('Full-cream Milk',1.85,'L','foh_i_full_cream_milk'),('Matcha powder',150,'kg','foh_i_matcha_powder'),('Coconut Water',2.7,'L','foh_i_coconut_water'),
('Strawberry Jam',10.13,'kg','foh_i_strawberry_jam'),('Milklab Oatmilk',3,'L','foh_i_milklab_oatmilk'),('Soda water',0.92,'L','foh_i_soda_water'),
('Passionfruit Syrup',11.38,'kg','foh_i_passionfruit_syrup'),('Red Grape Syrup',11.38,'kg','foh_i_red_grape_syrup'),('Lemon Syrup',11.38,'kg','foh_i_lemon_syrup'),
('Angostura Bitter',100,'L','foh_i_angostura_bitter'),('Pepsi Max',0.98,'can','foh_i_pepsi_max'),('Lemonade',0.87,'can','foh_i_lemonade'),('Pepsi',0.98,'can','foh_i_pepsi'),
('Sunkist Orange',0.87,'can','foh_i_sunkist_orange'),('Spring Water',0.55,'btl','foh_i_spring_water'),
('Sesame Oil',10.92,'L','boh_i_sesame_oil'),('Worcestershire Sauce',12,'L',None,S),('Olive Oil',12.5,'L','boh_i_olive_oil'),('Mustard Seeded',10,'kg',None,D),
('Apple Cider Vinegar',3.78,'L','boh_i_apple_vinegar'),('Sun Rice',2.16,'kg',None,D),('Gochujang',3.39,'kg',None,S),('Crispy Flour',6,'kg',None,D),
('Cooking wine',2.5,'L','boh_i_cooking_wine'),('Vinegar',0.9,'L','boh_i_vinegar'),('Rice Paper',0.09,'pcs','boh_rice_papper'),('Soy Sauce',6.67,'L','boh_i_soy_sauce'),
('Oyster sauce',4.6,'L','boh_i_oyster_sauce'),('Fish Sauce',3.56,'L','boh_i_fish_sauce'),('Vegan Fish Sauce',4,'L',None,S),('Tomatoes Sauce',3,'L',None,S),
('Parsley Flake',40,'kg','boh_i_parsley_flake'),('Thai sweet chilli',4.4,'L',None,S),('Fried Garlic',11,'kg','boh_i_fried_garlic'),('Peanut Butter',12,'kg','boh_i_peanut_butter'),
('Honey',7.67,'kg','boh_i_honey'),('Sugar',1.42,'kg','boh_i_sugar'),('Salt',0.83,'kg','boh_i_salt'),('Paprika Powder',16,'kg','boh_i_paprika_powder'),
('Coconut Oil Spray',24,'kg',None,D),('Crushed Peanut',10,'kg','boh_crushed_peanut'),('Rice Malt Syrup',8.4,'kg','boh_i_rice_maple_syrup'),('Vermicelli Noodle',6.28,'kg','boh_vermicelli'),
('Pho noodle',3.5,'kg','boh_pho_noodle'),('Rock Sugar',3.7,'kg','boh_i_rock_sugar'),('Siracha',11.49,'L',None,S),('Pho spices',2,'pk','boh_i_pho_spice'),
('Five Spice',13.6,'kg','boh_i_five_spice'),('Thin Chilli Powder',12,'kg','boh_i_thin_chilli_powder'),('Corn Syrup',3.16,'kg','boh_i_corn_syrup'),('Chicken powder',9.75,'kg','boh_i_chicken_powder'),
('Icing Sugar',3.95,'kg','boh_i_icing_sugar'),('Ginger Powder',18,'kg','boh_i_ginger_powder'),('Onion Powder',11,'kg','boh_i_onion_powder'),('Garlic Powder',11,'kg','boh_i_garlic_powder'),
('Mushroom Powder',27.8,'kg','boh_i_mushroom_powder'),('Pepper Ground',20,'kg','boh_i_pepper'),('MSG',6.95,'kg','boh_i_msg'),('Oil',2.69,'L','boh_i_oil'),
('Lime Juice',8,'L',None,S),('Annatto seed',29,'kg','boh_i_annatto_seed'),('Galangal Powder',12.5,'kg',None,D),('Hue Shrimp paste',17.56,'kg',None,S),
('BBH Paste',30,'kg',None,S),('Laksa Paste',10.57,'kg',None,S),('Tamarind Paste',8.79,'kg',None,S),('Tomyum Paste',11.01,'kg',None,S),('Hoisin sauce',3.52,'kg','boh_i_hoisin_sauce'),
('Fried Shallots',9,'kg','boh_fried_shallots'),('Black Pepper sauce',12,'kg',None,S),('Coconut cream',8,'L','boh_i_coconut_cream'),('Palm Sugar',4,'kg','boh_i_palm_sugar'),
('Palm sugar syrup',2.86,'kg','boh_i_palm_sugar_syrup'),('Annatto Oil',4.83,'L','boh_i_annatto_oil'),
('Bean sprouts',3.99,'kg',None,F),('Thai Basil',35,'kg',None,F),('Carrot',1.95,'kg','boh_i_carrot'),('Carrot Shredded',4.99,'kg',None,F),('Chillies Long Red',10,'kg','boh_i_long_red_chilli'),
('Coriander',13.5,'kg',None,F),('Garlic Peeled',4.9,'kg','boh_i_fresh_garlic'),('Ginger',19.8,'kg','boh_i_ginger'),('Lemon',3.8,'kg',None,F),('Iceberg Lettuce',3.63,'kg','boh_lettuce'),
('Mint',21,'kg',None,F),('Vietnamese Mint',28,'kg',None,F),('Onion',1.6,'kg','boh_i_onion'),('Radish',5.99,'kg','boh_i_radish'),('Shallots',7.99,'kg','boh_i_shallots'),
('Spring Onion',7,'kg','boh_i_spring_onion'),('Salad mixed',10,'kg',None,F),('Zucchini Green',4.2,'kg','boh_i_zucchini'),('Coleslaw',7.25,'kg',None,F),('Corn (ea)',1.75,'pcs','boh_i_corn_whole'),
('Cucumber Lebanese',3,'kg','boh_cucumber'),('Lemongrass',45.67,'kg','boh_i_lemongrass'),('Green Chilli',12,'kg',None,F),
('Beef Brisket',15,'kg','boh_beef_brisket'),('Pork Belly',17,'kg',None,P),('Pork Chops',11.5,'kg',None,P),('Beef Ball',0.84,'kg','boh_beef_ball'),('Beef Marrow bone',3,'kg','boh_i_marrow_bone'),
('Chicken Maryland',11,'kg','boh_chicken_marryland'),('Beef Oyster slice',19.5,'kg',None,P),('Tofu',13,'kg','boh_tofu'),('Boiled chicken',6,'pcs',None,P),('Chicken Bone',0.7,'kg',None,P),('Chicken Drumstick',9,'kg',None,P),
('Frozen dough',0.6,'pcs','boh_frozen_dough'),('Pate',20,'kg','boh_frozen_pate'),('Eggs',0.28,'pcs','boh_i_eggs'),('Margarine',6,'kg',None,Z),('Mayonnaise',7.8,'kg','boh_i_mayo'),
('Frozen Chilli',9,'kg',None,Z),('Minced lemongrass',6,'kg',None,Z),('Frozen Spring roll',0.16,'pcs','boh_veggies_spring_roll'),('Supra Chips',4.74,'kg','boh_chips'),
('Hue Pork Loaf',0.31,'portion',None,Z),('Frozen Prawn',0.38,'pcs',None,Z),('Frozen Pineapple Squid',27,'kg',None,Z),('Frozen Octopus',0.78,'pcs',None,Z),
('Soy Marinate',8.41,'kg','boh_i_soy_marinate'),('Crispy Pork Powder',9.66,'kg','boh_i_crispy_pork_powder'),('Pickled Carrot',6.44,'kg','boh_pickled_carrot'),
('Vermicelli Fish Sauce',1.87,'L','boh_i_fish_sauce_dressing'),('Vermicelli Soy Sauce',3.34,'L','boh_i_vermicelli_soy_sauce'),('Chilli Paste',8.31,'kg','boh_chilli_paste'),
('Hoisin Peanut Sauce',5.12,'kg','boh_hoisin_peanut_sauce'),('Sweet Mayo',7.34,'kg','boh_i_sweet_mayo'),('Chilli Salt',9.93,'kg','boh_i_chilli_salt'),('Soy Mustard sauce',6.79,'kg','boh_i_soy_mustard_sauce'),
('Pork Marinated Sauce',8.83,'kg','boh_i_pork_marinate_sauce'),('Cooked Brisket',25,'kg',None,P),('Grilled Ck Drum',12.96,'kg',None,P),('Grilled Ck Maryland',2.54,'pcs',None,P),
('Lemongrass Tofu',0.22,'pcs',None,P),('Stir-fried Beef',25.76,'kg',None,P),('Crispy Pork (sheet)',28.66,'kg','boh_crispy_pork'),('Sweet Chilli Sauce',4.52,'kg',None,S),
('Laksa Master Paste',9.71,'kg',None,S),('Tomyum Master Paste',8.36,'kg',None,S),('BBH Master Paste',14.48,'kg',None,S),('Seafood Green Sauce',0.21,'portion',None,S),
('Black coffee',15.97,'L',None,'foh_powder'),('Coffee Base',10.41,'L',None,'foh_powder'),
]
PK=[('TA Bowl 1300ml',.257,'pcs'),('TA Lids 1300ml',.147,'pcs'),('TA Bowl 750ml',.145,'pcs'),('TA Lids 750ml',.099,'pcs'),('Rectangular Container',.158,'pcs'),('Rectangular Lids',.079,'pcs'),
('Sauce cup 70ml',.054,'pcs'),('Sauce cup 35ml',.045,'pcs'),('All Purpose Foil',15.84,'roll'),('Cling wrap',16.5,'roll'),('Snack box',.14,'pcs'),('Burger Box',.108,'pcs'),
('Wooden Fork',.018,'pcs'),('Wooden Spoon',.021,'pcs'),('Wooden Chopstick',.031,'pcs'),('Sugarcane Soup Spoon',.05,'pcs'),('Grease proof paper',.039,'pcs'),('TA bag',.198,'pcs'),
('Vinyl gloves',.036,'pcs'),('Poly Glove',.01,'pcs'),('Sushi roll container',.068,'pcs'),('TA cup',.092,'pcs'),('TA cup lids',.052,'pcs'),('Disposal cup',.04,'pcs'),
('Cup carry trays',.098,'pcs'),('Straw',.017,'pcs')]
# existing units to fix: id -> (unit, version, cat?)
FIX={'boh_beef_brisket':('kg',1),'boh_chicken_marryland':('kg',1),'boh_crushed_peanut':('kg',1),'boh_fried_shallots':('kg',1),'boh_frozen_pate':('kg',1),'boh_beef_ball':('kg',1),
'boh_cucumber':('kg',1),'boh_i_ginger':('kg',1),'boh_lettuce':('kg',1),'boh_tofu':('kg',2),'boh_vermicelli':('kg',1),'boh_pho_noodle':('kg',1),'boh_chips':('kg',1),
'boh_i_fried_garlic':('kg',1),'boh_i_coconut_cream':('L',1),'boh_crispy_pork':('kg',1)}
def slug(s): return 's_'+re.sub(r'[^a-z0-9]+','_',s.lower()).strip('_')
prices={};writes=[];n=0
import os
os.makedirs('w',exist_ok=True)
def put(op,col,id,data,ver=None):
    f=f'w/{col}_{id}.json';json.dump(data,open(f,'w'))
    w={'op':op,'collection':col,'doc_id':id,'file_path':os.path.abspath(f)}
    if ver:w['if_version']=ver
    writes.append(w)
UM={'lt':'L'}
for r in R:
    name,price,u,eid=r[:4]
    if eid: prices[eid]=price
    else:
        cat=r[5-1] if len(r)>4 else None
        sec='FOH' if cat.startswith('foh') else 'BOH'
        iid=slug(name);prices[iid]=price
        put('set','items',iid,{'name':name,'unit':u,'par':0,'section':sec,'cat':cat,'off':True})
for name,price,u in PK:
    iid=slug(name);prices[iid]=price
    put('set','items',iid,{'name':name,'unit':u,'par':0,'section':'FOH','cat':'kil68wmitdmndhqwthdi','off':True})
# also reuse prices for duplicates
prices['boh_i_condensed_milk']=7.98;prices['boh_i_milk']=1.85;prices['boh_i_minced_garlic']=4.9;prices['boh_i_salt_flake']=14.25
for i,(u,v) in FIX.items():
    d=json.load(open(f'../db/items/{i}.json'));d=d.get('data',d);d['unit']=u
    if i=='boh_i_fried_garlic':d['cat']='boh_dry'
    put('update','items',i,d,v)
json.dump({'p':prices},open('prices.json','w'))
json.dump(writes,open('writes.json','w'))
print(len(writes),len(prices))
