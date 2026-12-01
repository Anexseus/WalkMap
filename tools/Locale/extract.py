import re,glob,json,sys
SKIP={'WalkMap_Locale.lua','WalkMap_Locale_deDE.lua','WalkMap_Locale_frFR.lua','WalkMap_QuestBlacklist.lua','WalkMap_RevealData.lua','WalkMap_DungeonMapData.lua','WalkMap_Data.lua'}
lit=re.compile(r'"((?:[^"\\\n]|\\.)*)"')
out={}
def excluded_spans(s):
    spans=[]
    # functions whose output is for us: debug report, Status()
    for m in re.finditer(r'\n(local )?function [\w.:]*(Status|DebugReport|debugReport|Debug|Trace|status)\w*\(',s):
        start=m.start()
        # find 'end' at column 0 after start
        e=re.search(r'\nend\b',s[start+1:])
        spans.append((start,start+1+(e.end() if e else 0)))
    return spans
for f in sorted(glob.glob('*.lua')):
    if f in SKIP: continue
    s=open(f,encoding='utf-8').read()
    spans=excluded_spans(s)
    for m in lit.finditer(s):
        a=m.start()
        if any(x<=a<y for x,y in spans): continue
        line=s[s.rfind('\n',0,a)+1:s.find('\n',a)]
        if line.strip().startswith('--'): continue
        pre=line[:line.find(m.group(0))] if m.group(0) in line else ''
        if '--' in pre: continue
        t=m.group(1)
        if not re.search(r'[A-Za-z]{2}',t): continue
        if re.fullmatch(r'[A-Z0-9_]+',t): continue          # events, constants
        if re.fullmatch(r'[a-z][A-Za-z0-9_]*',t): continue   # keys/fields
        if re.fullmatch(r'__\w+(:.*)?',t): continue
        if '\\\\' in t or t.startswith('Interface') or t.endswith('.lua') or t.endswith('.blp') or t.endswith('.tga'): continue
        if re.fullmatch(r'[A-Z][A-Za-z0-9]+',t) and re.search(r'[a-z][A-Z]',t): continue  # CamelCase identifiers
        if re.search(r'(Template|Frame|Button|MicroButton|Mixin)$',t) and ' ' not in t: continue
        if t.startswith(('gamepad-','Gamepad','UI-','ui-','%')) and ' ' not in t: continue
        if re.fullmatch(r'[\w-]+:[\w-]+',t): continue
        if t.startswith('/') and ' ' not in t: continue
        out.setdefault(t,set()).add(f)
print(len(out))
json.dump({k:sorted(v) for k,v in out.items()},open('/home/claude/l10n/static.json','w'),indent=0,ensure_ascii=False)
