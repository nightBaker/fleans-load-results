import json,glob,os
for p in sorted(glob.glob('/tmp/lt/results-ldfine/*/long-diverse.summary.json')):
    d=json.load(open(p)); m=d['metrics']; g=lambda k:m[k].get('values',m[k])
    c=g('ld_completed')
    print(os.path.basename(os.path.dirname(p)).ljust(8), f"completed={c['passes']} not={c['fails']}", ' '.join(f"{k[3:]}={g(k)['med']:.0f}/{g(k)['p(90)']:.0f}/{g(k)['p(95)']:.0f}" for k in ['ld_stage_to_approval','ld_stage_to_review','ld_stage_to_confirm','ld_stage_to_completed','ld_end_to_end','ld_engine_duration']))
