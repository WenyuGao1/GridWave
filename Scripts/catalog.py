"""Compile verified upstream files into the app's offline regional index and historical series.
Run from the checkout, passing the directory of source downloads documented in DATA_SOURCES.md.
"""
import csv, json, sys, collections, datetime as dt, calendar
from pathlib import Path
src=Path(sys.argv[1])
dest=Path('Resources')
def read(k):
    return json.loads((src/k).read_text())
def csvrows(k):
    return csv.DictReader((src/k).open(encoding='utf-8-sig'))
def save(file,obj):
    file.write_text(json.dumps(obj,ensure_ascii=False,separators=(',',':')))
iso={r['ISO3166-1-Alpha-3']:r['ISO3166-1-Alpha-2'] for r in csvrows('country')}
iso['XKX']='XK'
coords={r['country']:(float(r['latitude']),float(r['longitude'])) for r in csvrows('loc') if r['latitude']}
coords.update(SS=(7.9,30.2),XK=(42.6,20.9),EU=(50.8,4.4))
catalog=[]
def add(i,c,provider,tz,continent='Europe',label=None,market=None,period=None,loc=None):
    lat,lon=loc or coords[c]
    catalog.append(dict(id=i,country=c,provider=provider,tz=tz,continent=continent,lat=lat,lon=lon,label=label,market=market,period=period))
add('GB','GB','gb','Europe/London',label='Great Britain',loc=(54.4,-2.4))
cities='DE Berlin FR Paris ES Madrid IT Rome PT Lisbon NL Amsterdam BE Brussels CH Zurich AT Vienna DK Copenhagen NO Oslo SE Stockholm FI Helsinki PL Warsaw IE Dublin CZ Prague BA Sarajevo BG Sofia CY Asia/Nicosia EE Tallinn GE Asia/Tbilisi GR Athens HR Zagreb HU Budapest LT Vilnius LU Luxembourg LV Riga MD Chisinau ME Podgorica MK Skopje RO Bucharest RS Belgrade SI Ljubljana SK Bratislava UA Kyiv XK Belgrade EU Brussels ALL Brussels UK London'.split()
prices={}
for f in src.glob('price-*'):
    if f.name=='price-data':continue
    obj=read(f.name)
    if 'CC BY 4.0' in obj['license_info'] and 'SMARD' in obj['license_info'] and any(x is not None for x in obj['price']):prices[f.name[6:]]=True
for country,city in zip(cities[::2],cities[1::2]):
    if country in ('UK','EU','ALL'):continue  # incomplete partial aggregates
    try:a=read(country.lower()+'.json')
    except (FileNotFoundError,json.JSONDecodeError):continue
    if not any(p['name']=='Load' and any(x is not None for x in p['data']) for p in a['production_types']):continue
    bzn='DE-LU' if country in ('DE','LU') else country
    tz=city if '/' in city else 'Europe/'+city
    add(country,{'UK':'GB','ALL':'EU'}.get(country,country),'europe',tz,'Asia' if country in ['CY','GE'] else 'Europe',
        label={'EU':'European Union','ALL':'Europe aggregate','UK':'UK series · Energy-Charts'}.get(country),
        market=bzn if bzn in prices else None)
add('FR-RTE','FR','rte','Europe/Paris',label='France · RTE')
for code,city,loc in [('DK1','Copenhagen',(56.2,9.3)),('DK2','Copenhagen',(55.6,11.8)),('NO2','Oslo',(59,7.6)),('SE4','Stockholm',(56.3,14.2)),('IT-North','Rome',(45.2,10.2))]:
    if code in prices:add(code,code[:2],'market','Europe/'+city,market=code,label=code,loc=loc)
gbcoords=[(57.6,-4.2),(55.9,-3.6),(54.1,-2.8),(55,-1.8),(53.9,-1.2),(53.1,-3.5),(51.8,-3.8),(52.4,-2.2),(52.9,-1.1),(52.3,0.9),(50.7,-3.8),(51.2,-1.6),(51.5,-.12),(51.1,.4),(52.6,-1.6),(56.8,-4.3),(52.3,-3.6)]
for r,loc in zip(read('gbreg')['data'][0]['regions'],gbcoords):
    add('GB-'+str(r['regionid']),'GB','carbon','Europe/London',label=r['shortname'],loc=loc)
for i,n,loc in [('SIN','Brazil · SIN',(-13,-49)),('N','Brazil · North',(-4,-58)),('NE','Brazil · Northeast',(-8,-40)),('S','Brazil · South',(-28,-52)),('SE','Brazil · SE/CW',(-20,-49))]:
    add('BR-'+i,'BR','ons','America/Sao_Paulo','South America',label=n,loc=loc)
us={r['respondent']:r['respondent-name'] for r in read('us')['response']['data'] if r.get('value') is not None}
for ba,city,lat,lon in [('PJM','New_York',40,-78),('CISO','Los_Angeles',36,-120),('ERCO','Chicago',31,-99),('NYIS','New_York',43,-75),('MISO','Chicago',43,-91),('ISNE','New_York',43,-71),('SWPP','Chicago',38,-98),('BPAT','Los_Angeles',46,-120),('TVA','Chicago',36,-86),('AZPS','Phoenix',34,-112),('FPL','New_York',27,-81),('US48','New_York',39,-98)]:
    if ba in us:add('US-'+ba,'US','eia','America/'+city,'North America',label=us[ba],loc=(lat,lon))
fuels={'Gas':'Natural gas','Bioenergy':'Biomass','Solar':'Solar','Wind':'Wind','Coal':'Coal','Other renewables':'Other renewables','Hydro':'Hydro','Nuclear':'Nuclear','Other fossil':'Other fossil'}
fields={'Total generation':'Generation','Demand':'Demand','Net imports':'Net imports','Clean':'Low carbon','Renewables':'Renewables'}
share={'Clean':'Low-carbon share','Fossil':'Fossil share','Renewables':'Renewable share','Solar':'Solar share','Wind':'Wind share','Nuclear':'Nuclear share'}
for k,suffix,mode,keep in [('month','M','monthly',12),('ember','Y','annual',10)]:
    rows=collections.defaultdict(dict)
    continents={}
    for r in csvrows(k+'.csv'):
        if not r['ISO 3 code'] or r['Area type']!='Country or economy': continue
        country=iso[r['ISO 3 code']]
        continents[country]=r['Continent']
        dtkey=r.get('Year') or r['Date'][:7]
        obs=rows[country].setdefault(dtkey,dict(mix={},values={}))
        f=r['Electricity source']
        if r.get('Generation (TWh)'):
            value=round(float(r['Generation (TWh)'])*1e6,6)
            if f in fuels:obs['mix'][fuels[f]]=value
            if f in fields:obs['values'][fields[f]]=value
        if f in share and r.get('Share of generation (%)'): obs['values'][share[f]]=float(r['Share of generation (%)'])
        if f=='Total generation':
            if r.get('Emissions intensity (gCO2e/kWh)'): obs['values']['Carbon intensity']=float(r['Emissions intensity (gCO2e/kWh)'])
            if r.get('Capacity (GW)'): obs['values']['Installed capacity']=round(float(r['Capacity (GW)'])*1000,6)
    for c,obs in sorted(rows.items()):
        series=[]
        for key,r in sorted(obs.items()):
            if 'Generation' not in r['values']:continue
            d=dt.datetime.fromisoformat(key+('-01-01' if mode=='annual' else '-01')).replace(tzinfo=dt.timezone.utc)
            end=d.replace(year=d.year+1) if mode=='annual' else d+dt.timedelta(days=calendar.monthrange(d.year,d.month)[1])
            r.update(t=int(d.timestamp()),seconds=int((end-d).total_seconds()))
            period=key
            series.append(r)
        if not series: continue
        i=c+'-'+suffix
        add(i,c,mode,'UTC',continents[c],period=period)
        save(dest/'Archive'/(i+'.json'),series[-keep:])
assert len(catalog)==len(set(r['id'] for r in catalog))
save(dest/'Catalog.json',catalog)
print(len(catalog),collections.Counter(r['provider'] for r in catalog),len(set(r['country'] for r in catalog)-{'EU'}))

