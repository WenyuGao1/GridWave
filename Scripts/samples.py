import json, pathlib,sys
src=pathlib.Path(sys.argv[1])
out=pathlib.Path('Tests/Fixtures')
def load(f): return json.loads((src/f).read_text())
def save(f,d): (out/f).write_text(json.dumps(d,separators=(',',':')))
zones=json.load(open('Resources/Catalog.json'))
eu={}
for z in zones:
    if z['provider']!='europe': continue
    data=load(z['id'].lower()+'.json')
    keep=96 if z['id'] in ['DE','FR'] else 4
    data['unix_seconds']=data['unix_seconds'][-keep:]
    for c in data['production_types']: c['data']=c['data'][-keep:]
    eu[z['id']]=data
save('europe.json',eu)
save('prices.json',{z['market']:load('price-'+z['market']) for z in zones if z['market']})
for name,path in [('gb','datasets-INDO'),('fuel','FUELHH'),('flow','cbpf-data'),('carbon','gbint'),('eia','eia2'),('regional','gbregions'),('forecast','public_power_forecast-data')]:
    d=load(path)
    if name=='fuel':d=d[:20*5]
    save(name+'.json',d)
save('rte.json',{'results':load('rt')['results'][:3]})
save('neso.json',{'result':{'records':load('nesoa')['result']['records'][:2]}})
save('freq.json',{'data':load('system-frequency')['data'][-2:]})
save('match.json',{'GB':next(r for r in load('gbweb')['data'] if r['startTime']=='2026-12-15T20:00:00Z'),'DE':load('deweb')['data'][-1],'FR':load('fr2')['data'][-1]})
(out/'ons.csv').write_text('\n'.join((src/'ons').read_text().splitlines()[-10:]))

