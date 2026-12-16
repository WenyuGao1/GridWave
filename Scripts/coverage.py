"""Describe the shipped catalog and fixed integration sample, without granting live status."""
import csv, json, datetime as dt, sys, pathlib
src=pathlib.Path(sys.argv[1])
areas={r['ISO3166-1-Alpha-3']:r['ISO3166-1-Alpha-2']for r in csv.DictReader((src/'country').open())}
areas['XKX']='XK'
names={areas[r['ISO 3 code']]:r['Area'] for r in csv.DictReader((src/'ember.csv').open()) if r['ISO 3 code']}
catalog=json.load(open('Resources/Catalog.json'))
eu=json.load(open('Tests/Fixtures/europe.json'))
with open('REGIONS.md','w') as f:
    def line(s):print(s,file=f)
    line('# GridWave coverage · 15 December 2026\n')
    line('The catalog has 372 entries for 209 countries and economies. Different scopes and periods for the same territory are separate entries. Times below are sample interval starts in UTC. Publication varies by operator. A country in the archive does not imply access to its current grid.\n')
    for k,title in [('gb','Great Britain · Elexon and NESO'),('europe','Public grids · Energy-Charts.info'),('rte','RTE · mainland France'),('market','Price only · open bidding zones'),('carbon','Great Britain · regional carbon forecasts only'),('ons','ONS · Brazilian interconnected system, delayed'),('eia','EIA · hourly demand with a personal key'),('monthly','Ember · historical monthly energy'),('annual','Ember · historical annual energy')]:
        z=[r for r in catalog if r['provider']==k]
        line('## '+title+' ('+str(len(z))+')\n')
        line('| Code | Area | Time zone or period basis | Market | Sample or last period |')
        line('|---|---|---|---|---|')
        for a in z:
            code=a['id']; stamp=a['period'] or '—'
            if code in eu:
                ts=eu[code]['unix_seconds']
                stamp=dt.datetime.fromtimestamp(ts[-1],dt.timezone.utc).strftime('%m-%d %H:%M')+' · '+str((ts[-1]-ts[-2])//60)+' min'
            line('| '+' | '.join([code,a['label'] or names[a['country']],a['tz'],a['market'] or '—',stamp])+' |')
        line('')
