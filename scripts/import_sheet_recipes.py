import json,re,os,glob
exec(open('gen.py').read().split("# existing units to fix")[0].split("R=[",1)[0])  # defs only
src=open('gen.py').read()
R=eval('['+src.split("R=[",1)[1].split("\nPK=[",1)[0])
slug=lambda s:'s_'+re.sub(r'[^a-z0-9]+','_',s.lower()).strip('_')
NM={}
for r in R:
    NM[r[0].lower()]=r[3] or slug(r[0])
al={'peper ground':'pepper ground','hoisin':'hoisin sauce','carrot sherred':'carrot shredded','green chiili':'green chilli','chicken drumstick fl/so':'chicken drumstick','chicken maryland fl/so':'chicken maryland','corn':'corn (ea)','pepsi (375ml)':'PEPSICAN','sun rice':'SUNRICE'}
PREP={'soy marinate':'boh_i_soy_marinate','crispy pork powder':'boh_i_crispy_pork_powder','pickled carrot':'boh_pickled_carrot','vermicelli fish sauce':'boh_i_fish_sauce_dressing','egg mayo':'s_egg_mayo','chilli paste':'boh_chilli_paste','vermicelli soy sauce':'boh_i_vermicelli_soy_sauce','beef pho stock':'boh_pho_stock','veggies stock':'boh_veggies_stock','chicken pho stock':'s_chicken_pho_stock','pork marinated sauce':'boh_i_pork_marinate_sauce','pork overnight marinated sauce':'s_pork_overnight_sauce','hoisin peanut sauce':'boh_hoisin_peanut_sauce','sweet mayo':'boh_i_sweet_mayo','chilli salt':'boh_i_chilli_salt','seafood green sauce':'s_seafood_green_sauce','lemongrass tofu':'s_lemongrass_tofu','sweet chilli sauce':'s_sweet_chilli_sauce','soy mustard sauce':'boh_i_soy_mustard_sauce','crispy pork':'boh_crispy_pork','laksa master paste':'s_laksa_master_paste','tomyum master paste':'s_tomyum_master_paste','bbh master paste':'s_bbh_master_paste','black coffee':'s_black_coffee','coffee base':'s_coffee_base','salted cream':'s_salted_cream','matcha batch':'s_matcha_batch','matcha cream':'s_matcha_cream','milk base':'s_milk_base','pork overnight marinated sauce':'s_pork_overnight_sauce','cooked rice':'s_cooked_rice','sliced beef marinated':'s_sliced_beef_marinated','grilled pork chops':'s_grilled_pork_chops','fried chicken':'s_fried_chicken','stir-fried beef':'s_stir_fried_beef'}
FOHM={'sea salt flake':'foh_i_sea_salt_flake','condensed milk':'foh_i_condensed_milk','full-cream milk':'foh_i_full_cream_milk'}
BOHM={'sea salt flake':'boh_i_salt_flake','condensed milk':'boh_i_condensed_milk','full-cream milk':'boh_i_milk'}
def rid(n,sec):
    k=n.strip().lower();k=al.get(k,k)
    if k=='PEPSICAN':return 's_pepsi_can'
    if k=='SUNRICE':return 's_sun_rice'
    if sec=='FOH' and k in FOHM:return FOHM[k]
    if sec=='BOH' and k in BOHM:return BOHM[k]
    if k in PREP:return PREP[k]
    if k in NM:return NM[k]
    raise Exception('unmapped '+n)
# name|section|out name|outQty|est|ings
T="""Black coffee|FOH|1.1|0|Coffee grinded:0.5,Sea Salt Flake:0.005
Coffee Base|FOH|2|0|Black coffee:1,Oatly Milk:0.6,Condensed Milk:0.4
Salted Cream|FOH|10|0|Nestle Milk Powder:0.1,Sea Salt Flake:0.007,Condensed Milk:0.05,Thicken Cream:0.2,Full-cream Milk:0.2
Matcha batch|FOH|1|0|Matcha powder:0.004
Matcha cream|FOH|1|0|Matcha powder:0.005,Thicken Cream:0.05,Condensed Milk:0.02,Full-cream Milk:0.02
Milk Base|FOH|1|0|Milklab Oatmilk:0.1,Condensed Milk:0.02
Soy Marinate|BOH|4|0|Soy Sauce:2.7,Sugar:0.8,Mushroom Powder:0.24,Peper Ground:0.003,Corn Syrup:0.6,Pepsi (375ml):2,Sesame Oil:0.1,Ginger Powder:0.015,Onion Powder:0.015,Garlic Powder:0.015,Garlic Peeled:0.45
Crispy Pork Powder|BOH|1.35|0|Chicken powder:0.5,Icing Sugar:0.25,Onion Powder:0.25,Garlic Powder:0.25,Peper Ground:0.05,Five Spice:0.05
Pickled Water|BOH||0|Salt:0.02,Sugar:3,Vinegar:3
Pickled Carrot|BOH|8|0|Carrot Sherred:10,Sugar:1,Salt:0.25
Vermicelli Fish Sauce|BOH|15|0|Sea Salt Flake:0.015,Sugar:5,Vinegar:2.5,Corn Syrup:2.5,Fish Sauce:3
Egg Mayo|BOH|0.7|0|Salt:0.003,Icing Sugar:0.06,Oil:0.6,Eggs:5,Lime Juice:0.005
Chilli Paste|BOH|5|0|Salt:0.03,Sugar:1,Frozen Chilli:2,Chillies Long Red:1,Garlic Peeled:0.5,Vegan Fish Sauce:0.5,MSG:0.1,Annatto Oil:0.3,Fried Garlic:0.5
Vermicelli Soy Sauce|BOH|1.5|0|Soy Sauce:0.6,Sugar:0.35,Vinegar:0.3,Garlic Peeled:0.05
Beef Pho stock|BOH|49|0|Sea Salt Flake:0.156,Rock Sugar:0.3,MSG:0.02,Fish Sauce:0.2,Chicken powder:0.2,Onion:1.5,Shallots:0.5,Ginger:0.3,Pho spices:1,Beef Marrow bone:4
Veggies stock|BOH|49|0|Sea Salt Flake:0.175,Rock Sugar:0.125,Mushroom Powder:0.25,MSG:0.25,Onion:1.5,Shallots:0.5,Ginger:0.3,Vegan Fish Sauce:0.2,Radish:1,Carrot:1,Zucchini Green:1,Corn:2
Chicken Pho stock|BOH|49|0|Sea Salt Flake:0.156,Rock Sugar:0.3,MSG:0.02,Fish Sauce:0.2,Chicken powder:0.2,Onion:1.5,Shallots:0.5,Ginger:0.3,Pho spices:1,Chicken Bone:5,Boiled chicken:2
Pork Marinated Sauce|BOH|4|0|Fish Sauce:0.18,Soy Sauce:0.18,Oyster sauce:0.27,Five Spice:0.03,Corn Syrup:0.9,Oil:0.135,Cooking wine:0.12,Honey:0.3,Full-cream Milk:0.3,Chicken powder:0.4,Peper Ground:0.03,Rice Malt Syrup:0.15,Condensed Milk:0.3,MSG:0.09,Sesame Oil:0.135,Annatto Oil:0.135,Lemongrass:0.24,Shallots:0.24,Spring Onion:0.24
Pork Overnight Marinated Sauce|BOH|1|0|Pork Marinated Sauce:1,Coconut Water:0.5,Full-cream Milk:0.3,Oil:0.1,Condensed Milk:0.15
BBH Master Paste|BOH|2|0|Minced lemongrass:1,Shallots:0.5,Garlic Peeled:0.25,Thin Chilli Powder:0.15,Paprika Powder:0.1,Annatto Oil:0.25,Hue Shrimp paste:0.25,BBH Paste:0.25,Sugar:0.1,Salt:0.06,Chicken powder:0.08,MSG:0.04
Laksa Master Paste|BOH|1.8|0|Laksa Paste:1,Minced lemongrass:0.2,Garlic Peeled:0.08,Shallots:0.1,Ginger:0.05,Galangal Powder:0.1,Oil:0.15,Coconut cream:0.15,MSG:0.01,Palm Sugar:0.15
Tomyum Master Paste|BOH|0.4|0|Fish Sauce:0.1,Sugar:0.1,MSG:0.03,Siracha:0.05,Tomatoes Sauce:0.04,Tomyum Paste:0.1,Tamarind Paste:0.1
Hoisin Peanut Sauce|BOH|12|0|Hoisin:4.5,Peanut Butter:2.25,Coconut cream:2,Palm sugar syrup:0.9
Sweet Mayo|BOH|2.5|0|Mayonnaise:2.1,Lime Juice:0.16,Sugar:0.08,Full-cream Milk:0.315
Chilli Salt|BOH|0.4|0|Thin Chilli Powder:0.1,Chicken powder:0.12,Paprika Powder:0.1
Seafood Green Sauce|BOH|60|0|Fish Sauce:0.5,Lime Juice:0.5,Condensed Milk:0.4,Palm sugar syrup:0.2,Garlic Peeled:0.06,Coriander:0.05,Green Chiili:0.15
Lemongrass Tofu|BOH|66|0|Tofu:1,Soy Marinate:0.1,Sesame Oil:0.03,Oil:0.03,Garlic Peeled:0.03,Minced lemongrass:0.03
Cooked Rice|BOH|10|0|Sun Rice:1
Sweet Chilli Sauce|BOH|1|0|Tomatoes Sauce:0.2,Gochujang:0.1,Thin Chilli Powder:0.035,Corn Syrup:0.4,Sugar:0.2,Soy Sauce:0.1,Garlic Peeled:0.05,Peper Ground:0.001,Strawberry Jam:0.05,Worcestershire Sauce:0.015
Soy Mustard Sauce|BOH|0.9|0|Soy Sauce:0.21,Corn Syrup:0.4,Salt:0.002,Garlic Peeled:0.05,Sesame Oil:0.05,Apple Cider Vinegar:0.1,Olive Oil:0.15,Mustard Seeded:0.04
Grilled Ck Drum|BOH|11|0|Chicken Drumstick Fl/SO:15,Soy Marinate:0.9
Grilled Ck Maryland|BOH|68|0|Chicken Maryland Fl/SO:15,Soy Marinate:0.9
Crispy Pork|BOH|3|0|Pork Belly:5,Crispy Pork Powder:0.1
Sliced Beef Marinated|BOH|4|1|Beef Oyster slice:5,Soy Marinate:0.3
Grilled Pork Chops|BOH|45|0|Pork Overnight Marinated Sauce:1,Pork Chops:10
Stir-fried Beef|BOH|4|0|Beef Oyster slice:5,Soy Marinate:0.4,Sesame Oil:0.1,Garlic Peeled:0.1,Minced lemongrass:0.1
Fried Chicken|BOH|1|0|Chicken Drumstick Fl/SO:0.12,Crispy Flour:0.01"""
OUTID={'Pickled Water':None,'Milk Base':'s_milk_base','Matcha batch':'s_matcha_batch','Matcha cream':'s_matcha_cream'}
os.makedirs('rw',exist_ok=True)
writes=[];names=[]
for n,line in enumerate(T.split('\n')):
    nm,sec,oq,est,ings=line.split('|')
    out=None if nm=='Pickled Water' else rid(nm,sec)
    d={}
    for p in ings.split(','):
        k,q=p.rsplit(':',1);i=rid(k,sec);d[i]=round(d.get(i,0)+float(q),4)
    rec={'name':nm,'section':sec,'yield':'','note':'','ings':[{'item':i,'qty':q} for i,q in d.items()],'out':out,'outQty':float(oq) if oq else None,'outEst':est=='1','ord':n}
    if not out:del rec['out']
    if rec['outQty'] is None:del rec['outQty']
    iid='rc_'+re.sub(r'[^a-z0-9]+','_',nm.lower()).strip('_')
    json.dump(rec,open(f'rw/{iid}.json','w'))
    writes.append({'op':'set','collection':'recipes','doc_id':iid,'file_path':'rw/'+iid+'.json'})
print(len(writes))
# new items
NEW=[('s_pepsi_can','Pepsi (can)','can','BOH','boh_dry'),('s_egg_mayo','Egg Mayo','kg','BOH','boh_sauce'),('s_chicken_pho_stock','Chicken Pho stock','portion','BOH','boh_stocks'),
('s_cooked_rice','Cooked Rice','portion','BOH','boh_dry'),('s_sliced_beef_marinated','Sliced Beef Marinated','kg','BOH','boh_proteins'),('s_grilled_pork_chops','Grilled Pork Chops','portion','BOH','boh_proteins'),
('s_pork_overnight_sauce','Pork Overnight Marinated Sauce','portion','BOH','boh_sauce'),('s_fried_chicken','Fried Chicken','portion','BOH','boh_proteins'),
('s_salted_cream','Salted Cream','portion','FOH','foh_milk'),('s_matcha_batch','Matcha batch','portion','FOH','foh_powder'),('s_matcha_cream','Matcha cream','portion','FOH','foh_milk'),('s_milk_base','Milk Base','portion','FOH','foh_milk')]
iw=[]
for i,n,u,sec,c in NEW:
    json.dump({'name':n,'unit':u,'par':0,'section':sec,'cat':c,'off':True},open(f'rw/i_{i}.json','w'))
    iw.append({'op':'set','collection':'items','doc_id':i,'file_path':f'rw/i_{i}.json'})
for i,v in (('boh_pho_stock',2),('boh_veggies_stock',2)):
    d=json.load(open(f'../db/items/{i}.json'));d=d.get('data',d);d['unit']='portion'
    json.dump(d,open(f'rw/i_{i}.json','w'));iw.append({'op':'update','collection':'items','doc_id':i,'file_path':f'rw/i_{i}.json','if_version':v})
# price additions
pr=json.load(open('prices.json'))['p'];pr['s_pepsi_can']=0.98;json.dump({'p':pr},open('prices2.json','w'))
json.dump({'recipes':writes,'items':iw},open('rwrites.json','w'))
print(len(iw))
