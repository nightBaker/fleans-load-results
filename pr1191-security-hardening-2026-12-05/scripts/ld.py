import json,glob,os
for p in sorted(glob.glob('/tmp/lt/results-ld/*/long-diverse.summary.json')):
    d=json.load(open(p)); m=d['metrics']; g=lambda k:m[k].get('values',m[k])
    c=g('ld_completed'); e=g('ld_end_to_end'); en=g('ld_engine_duration')
    st=[ch for grp in (d['root_group']['groups'] if isinstance(d['root_group']['groups'],list) else d['root_group']['groups'].values()) for ch in (grp['checks'] if isinstance(grp['checks'],list) else grp['checks'].values())][0]
    print(f"{os.path.basename(os.path.dirname(p)):8} completed={c['passes']} starts_rejected={st['fails']} e2e med={e['med']:.0f} p95={e['p(95)']:.0f} engine med={en['med']:.0f} p95={en['p(95)']:.0f} mismatch={g('ld_path_mismatch')['passes']} failed={g('ld_instance_failed')['passes']}")
