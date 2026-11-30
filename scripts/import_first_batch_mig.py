import json,re
exec(open('gen.py').read().split("wr=[]")[0].replace("print(","#"))
units={}
for g,s in raw.items():
    for e in s.split(';'):
        n,u=e.rsplit(' ',1);units[items[n]]=u
newitems=[('boh_i_crispy_pork_powder','Crispy pork powder','kg','boh_dry'),('boh_i_soy_marinate','Soy marinate','kg','boh_sauce'),('boh_i_fish_sauce_dressing','Fish sauce dressing','L','boh_sauce'),('boh_i_pork_marinate_sauce','Pork marinate sauce','kg','boh_sauce'),('boh_i_sweet_mayo','Sweet mayo','kg','boh_sauce'),('boh_i_chilli_salt','Chilli salt','kg','boh_dry'),('boh_i_tarta_sauce','Tarta sauce','kg','boh_sauce'),('boh_i_vermicelli_soy_sauce','Vermicelli soy sauce','L','boh_sauce'),('boh_i_apple_sauce','Apple sauce','kg','boh_sauce'),('boh_i_honey_butter_garlic_sauce','Honey butter garlic sauce','kg','boh_sauce'),('boh_i_soy_mustard_sauce','Soy mustard sauce','kg','boh_sauce')]
for i,n,u,c in newitems: units[i]=u
units.update({'boh_prawn':'kg'})
water={'r_fish_sauce':5,'r_chilli_paste':5,'r_pork_marinate':.5,'r_hoisin_peanut':4.5,'r_vermicelli_soy':.6}
out={'r_mayo':'boh_i_mayo','r_crispy_pork_powder':'boh_i_crispy_pork_powder','r_soy_marinate':'boh_i_soy_marinate','r_pickled_carrot':'boh_pickled_carrot','r_fish_sauce':'boh_i_fish_sauce_dressing','r_chilli_paste':'boh_chilli_paste','r_pork_marinate':'boh_i_pork_marinate_sauce','r_egg_loaf':'boh_egg_loaf','r_hoisin_peanut':'boh_hoisin_peanut_sauce','r_annatto_oil':'boh_i_annatto_oil','r_sweet_mayo':'boh_i_sweet_mayo','r_chilli_salt':'boh_i_chilli_salt','r_tarta':'boh_i_tarta_sauce','r_pp_sr':'boh_pork_prawn_sr','r_veg_sr':'boh_veggies_spring_roll','r_vermicelli_soy':'boh_i_vermicelli_soy_sauce','r_apple_sauce':'boh_i_apple_sauce','r_beef_pho':'boh_pho_stock','r_veg_pho':'boh_veggies_stock','r_honey_butter':'boh_i_honey_butter_garlic_sauce','r_soy_mustard':'boh_i_soy_mustard_sauce','r_palm_syrup':'boh_i_palm_sugar_syrup'}
explicit={'r_pickled_carrot':10,'r_egg_loaf':2,'r_beef_pho':25,'r_veg_pho':10}
none={'r_pp_sr','r_veg_sr'}
fixed_est={'r_annatto_oil':2,'r_palm_syrup':1}
W=[]
for i,n,u,c in newitems: W.append({"op":"set","collection":"items","doc_id":i,"data":{"name":n,"unit":u,"par":0,"section":"BOH","cat":c}})
for i,u,v in [('boh_pickled_carrot','kg',1),('boh_chilli_paste','kg',2),('boh_hoisin_peanut_sauce','kg',2),('boh_egg_loaf','tray',1),('boh_pho_stock','L',1),('boh_veggies_stock','L',1)]:
    W.append({"op":"update","collection":"items","doc_id":i,"data":{"unit":u},"if_version":v})
for id,n,y,note,ings in R:
    d={"out":out[id]}
    if id in none: d["outQty"]=None;d["outEst"]=False
    elif id in explicit: d["outQty"]=explicit[id];d["outEst"]=False
    elif id in fixed_est: d["outQty"]=fixed_est[id];d["outEst"]=True
    else:
        s=sum(q for nm,q in ings if units[items[nm]] in('kg','L'))+water.get(id,0)
        d["outQty"]=round(s,3);d["outEst"]=True
    W.append({"op":"update","collection":"recipes","doc_id":id,"data":d,"if_version":1})
print(len(W));print(json.dumps(W,separators=(',',':')))
