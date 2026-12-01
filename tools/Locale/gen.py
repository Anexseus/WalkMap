import sys
import os
HERE=os.path.dirname(os.path.abspath(__file__)); ROOT=os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0,HERE)
import t1,t2,t3
def esc(s): return '"'+s.replace('\\','\\\\').replace('"','\\"').replace('\n','\\n')+'"'
strings=[]
for src in (t1.T,t2.T,t3.LABELS,t3.EXTRA):
    for e in src:
        if e[1] is None: continue
        strings.append(e)
for idx,(code,name) in enumerate([("deDE","German"),("frFR","French")],start=1):
    seen={}
    for e in strings: seen[e[0]]=e[idx]
    pats={}
    for e in t3.P: pats[e[0]]=e[idx]
    opts = 'nil'
    if code=="deDE":
        opts = '{agree = {\n        ["Reichweite der Markierungen"] = {["Alle"] = "Gesamte Minimap"},\n    }}'
    if code=="frFR":
        fem = {"Activé":"Activée","Désactivé":"Désactivée","Normal":"Normale","Petit":"Petite","Grand":"Grande",
               "Très grand":"Très grande","Moyen":"Moyenne","Compact":"Compacte","Étroit":"Étroite",
               "Automatique":"Automatique","Toutes":"Toute la minicarte"}
        fempl = {"Activé":"Activées","Désactivé":"Désactivées"}
        feminine = ["Taille des marqueurs","Taille du texte","Vente auto de la camelote","Portée des marqueurs",
                    "Aide des boutons","Carte du jeu dans les donjons","Roue de WalkMap en combat","Vue dégagée",
                    "Progression du groupe","Minicarte WalkMap","Navigation native à la manette","Langue",
                    "Apparence des fenêtres","Largeur"]
        plural = ["Zones de quête","Icônes de quête","Icônes de quête QuestieDB","Zones de quête du jeu","Quêtes affichées","Quêtes de bas niveau"]
        def tbl(d): return "{"+", ".join(f"[{esc(k)}] = {esc(v)}" for k,v in d.items())+"}"
        agree = []
        for l in feminine:
            d = dict(fem)
            if l != "Portée des marqueurs": d.pop("Toutes")
            agree.append(f"        [{esc(l)}] = {tbl(d)},")
        for l in plural: agree.append(f"        [{esc(l)}] = {tbl(fempl)},")
        opts = '{colon = " : ", agree = {\n' + "\n".join(agree) + '\n    }}'

    out=["-- SPDX-License-Identifier: GPL-3.0-or-later",
         "-- WalkMap. Copyright (C) 2026 Anexseus and Underbuks. See LICENSE.txt.",
         f"-- {name} ({code}). Keys are WalkMap's English texts; see WalkMap_Locale.lua.",
         "-- Corrections welcome: change the text on the right, keep the key on the left.",
         f'WalkMapLocale.Add("{code}", {{']
    for k in sorted(seen): out.append(f"    [{esc(k)}] = {esc(seen[k])},")
    out.append("}, {")
    for k in sorted(pats): out.append(f"    [{esc(k)}] = {esc(pats[k])},")
    out.append("}, "+opts+")")
    open(os.path.join(ROOT,f'WalkMap_Locale_{code}.lua'),'w',encoding='utf-8').write("\n".join(out)+"\n")
    print(code,len(seen),len(pats))
