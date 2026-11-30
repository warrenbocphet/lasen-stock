import json,re
S={'Sauce':'boh_sauce','Dry':'boh_dry','Veg':'boh_fresh','Meat':'boh_proteins'}
raw={
'Sauce':"Mayo kg;Soy sauce L;Fish sauce L;Veggies fish sauce L;Oyster sauce L;Hoisin sauce kg;Peanut butter kg;Coconut cream kg;Whole grain mustard kg;Apple puree kg;Corn syrup kg;Honey kg;Condensed milk kg;Rice maple syrup kg;Palm sugar syrup kg;Vinegar L;Apple vinegar L;Rice vinegar L;Cooking wine L;Lemon juice L;Cola L;Annatto oil L;Oil L;Sesame oil L;Olive oil L",
'Dry':"Sugar kg;Icing sugar kg;Salt kg;Salt flake kg;Pepper kg;Five spice kg;Chicken powder kg;Onion powder kg;Garlic powder kg;Ginger powder kg;Mushroom powder kg;MSG kg;Rock sugar kg;Palm sugar kg;Paprika powder kg;Thin chilli powder kg;Parsley flake kg;Pho spice pk;Glass noodle pk;Fungus kg;Mung bean kg;Corn kernels can;Annatto seed kg",
'Veg':"Carrot kg;Onion kg;Onion (whole) pcs;Shallots kg;Shallots (whole) pcs;Ginger pcs;Corn (whole) pcs;Spring onion kg;Shiitake mushroom kg;Taro kg;Cabbage kg;Radish kg;Zucchini kg;Small red chilli kg;Long red chilli kg;Lemongrass kg;Fresh garlic kg;Fried garlic kg;Minced garlic kg",
'Meat':"Pork mince kg;Marrow bone kg;Neck bone kg;Eggs pcs;Egg yolk pcs;Butter kg;Milk L"}
slug=lambda n:'boh_i_'+re.sub(r'[^a-z0-9]+','_',n.lower()).strip('_')
items={};writes_items=[]
for g,s in raw.items():
    for e in s.split(';'):
        name,unit=e.rsplit(' ',1)
        items[name]=slug(name)
        writes_items.append({"op":"set","collection":"items","doc_id":slug(name),"data":{"name":name,"unit":unit,"par":0,"section":"BOH","cat":S[g]}})
items['Prawn']='boh_prawn'
R=[]
def rec(id,name,yld,note,ings):R.append((id,name,yld,note,ings))
rec('r_mayo','House-made Mayo','','Lemon juice: 1 cap assumed to be 10 ml.',[('Egg yolk',5),('Oil',.6),('Sugar',.06),('Salt',.003),('Lemon juice',.01),('Mayo',.1)])
rec('r_crispy_pork_powder','Crispy Pork Powder','','',[('Chicken powder',.5),('Icing sugar',.25),('Onion powder',.25),('Garlic powder',.25),('Pepper',.1),('Five spice',.1)])
rec('r_soy_marinate','Soy Marinate','','',[('Soy sauce',2.7),('Sugar',.8),('Mushroom powder',.24),('Pepper',.003),('Corn syrup',.6),('Cola',.6),('Minced garlic',.45),('Ginger powder',.015),('Onion powder',.015),('Garlic powder',.015),('Sesame oil',.1)])
rec('r_pickled_carrot','Pickled Carrot','10 kg','Water 6 L (not tracked). Source also says ratio 10 kg carrot : 1 kg sugar : 250 g salt, which differs from the amounts here. Please check.',[('Carrot',10),('Salt',.02),('Sugar',3),('Vinegar',3)])
rec('r_fish_sauce','Fish Sauce (Rice & Vermicelli)','','Water 5 L (not tracked).',[('Sugar',5),('Corn syrup',2.5),('Fish sauce',3),('Vinegar',2.5),('Salt flake',.015)])
rec('r_chilli_paste','Chilli Paste','','Water 5 L (not tracked).',[('Small red chilli',2),('Long red chilli',1),('Fresh garlic',.5),('Fried garlic',.5),('Sugar',1),('Veggies fish sauce',.5),('Salt',.03),('MSG',.1),('Annatto oil',.3)])
rec('r_pork_marinate','Pork Marinate Sauce','','Water 0.5 L (not tracked).',[('Fish sauce',.18),('Soy sauce',1.8),('Oyster sauce',.27),('Five spice',.03),('Corn syrup',.9),('Oil',.135),('Cooking wine',.12),('Honey',.3),('Milk',.3),('Chicken powder',.4),('Pepper',.03),('Rice maple syrup',.15),('Condensed milk',.3),('MSG',.09),('Sesame oil',.135),('Annatto oil',.135),('Lemongrass',.24),('Shallots',.24),('Spring onion',.24)])
rec('r_egg_loaf','Egg Loaf','2 trays','Eggs 34 in total, of which 14 are yolk only (not tracked separately).',[('Pork mince',1),('Glass noodle',2),('Fungus',.35),('Eggs',34),('Fried garlic',.33),('Shallots',.33),('Salt',.007),('Chicken powder',.017),('Sugar',.034),('Pepper',.006),('Fish sauce',.065)])
rec('r_hoisin_peanut','Hoisin Peanut Sauce','','Hoisin = 2 cans. Water 4.5 L (not tracked).',[('Hoisin sauce',4.5),('Peanut butter',2.25),('Coconut cream',2.25),('Palm sugar syrup',.9)])
rec('r_annatto_oil','Annatto Oil','','Ratio 1 annatto seed : 2 oil. The batch size of 1 kg : 2 L is an assumption, please adjust.',[('Annatto seed',1),('Oil',2)])
rec('r_sweet_mayo','Sweet Mayo','','',[('Mayo',2.1),('Lemon juice',.16),('Sugar',.21),('Milk',.315)])
rec('r_chilli_salt','Chilli Salt (Chips)','','',[('Thin chilli powder',.1),('Paprika powder',.1),('Chicken powder',.12),('Sugar',.08)])
rec('r_tarta','Tarta Sauce','','',[('Mayo',2),('Lemon juice',.16),('Onion',.8),('Parsley flake',.004),('Sugar',.12),('Salt',.005)])
rec('r_pp_sr','Pork & Prawn Spring Roll','','The two ingredient lists in the source were added together.',[('Pork mince',1),('Prawn',1),('Egg yolk',10),('Chicken powder',.066),('Pepper',.004),('MSG',.03),('Carrot',.4),('Shiitake mushroom',.135),('Spring onion',.11),('Glass noodle',1),('Fungus',.2),('Onion',.4),('Taro',.4)])
rec('r_veg_sr','Veggies Spring Roll','','Mung bean soaked in 0.8 L water (not tracked).',[('Carrot',.6),('Shiitake mushroom',.2),('Spring onion',.16),('Glass noodle',2),('Fungus',.3),('Onion',.6),('Taro',.6),('Corn kernels',2),('Cabbage',1),('Egg yolk',6),('Mushroom powder',.16),('Pepper',.004),('MSG',.02),('Mung bean',.4)])
rec('r_vermicelli_soy','Vermicelli Soy Sauce','','Water 0.6 L (not tracked).',[('Sugar',.35),('Soy sauce',.6),('Rice vinegar',.3),('Minced garlic',.05)])
rec('r_apple_sauce','Apple Sauce','','',[('Apple puree',.35),('Mayo',.6),('Corn syrup',.3),('Apple vinegar',.1),('Olive oil',.1),('Salt',.002)])
rec('r_beef_pho','Beef Pho Stock','25 L','Water 25 L (not tracked). Cook 10 h after boiling. Beef brisket: cook 3 h.',[('Marrow bone',2),('Neck bone',2),('Rock sugar',.3),('Chicken powder',.2),('MSG',.02),('Salt flake',.15),('Fish sauce',.2),('Onion (whole)',6),('Shallots (whole)',15),('Ginger',6),('Corn (whole)',2),('Pho spice',1)])
rec('r_veg_pho','Veggies Pho Stock','10 L','Water 10 L (not tracked).',[('Radish',.5),('Carrot',.5),('Corn (whole)',2),('Zucchini',.5),('Rock sugar',.05),('Mushroom powder',.1),('MSG',.01),('Salt flake',.07),('Onion (whole)',3),('Ginger',3),('Shallots (whole)',5)])
rec('r_honey_butter','Honey Butter Garlic Sauce','','Butter at room temperature.',[('Butter',.5),('Minced garlic',.3),('Soy sauce',.06),('Sugar',.1),('Honey',.16),('Salt',.004),('Parsley flake',.001),('MSG',.001)])
rec('r_soy_mustard','Soy Mustard Sauce','','',[('Soy sauce',.21),('Corn syrup',.4),('Salt',.002),('Apple vinegar',.1),('Minced garlic',.05),('Sesame oil',.05),('Olive oil',.15),('Whole grain mustard',.04)])
rec('r_palm_syrup','Palm Sugar Syrup','','Water 1 L (not tracked). Boil until reduced by half.',[('Palm sugar',.5)])
wr=[]
for id,n,y,note,ings in R:
    for nm,_ in ings: assert nm in items,nm
    wr.append({"op":"set","collection":"recipes","doc_id":id,"data":{"name":n,"section":"BOH","yield":y,"note":note,"ings":[{"item":items[nm],"qty":q} for nm,q in ings]}})
allw=writes_items+[{"op":"update","collection":"items","doc_id":"boh_prawn","data":{"unit":"kg"},"if_version":1}]+wr
print(len(writes_items),len(wr),len(allw))
b=[allw[:50],allw[50:]]
for i,x in enumerate(b):
    open(f'/tmp/claude-0/-home-claude/128225dc-a0df-56fa-a593-14228cba5759/scratchpad/b{i}.json','w').write(json.dumps(x,separators=(',',':')))
    print(i,len(x))
