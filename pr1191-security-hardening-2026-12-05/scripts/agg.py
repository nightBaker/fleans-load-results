import json,glob,os,re
R='/tmp/lt/results'
rounds=sorted(os.listdir(R))
def summ(path):
    out={}
    if not os.path.exists(path): return out
    for line in open(path).read().splitlines()[1:]:
        p=[x.strip() for x in re.split(r'\s*\|\s*| +',line.strip(),maxsplit=0)]
        rate=p[0]; out[rate]=dict(started=int(p[1]),completed=int(p[2]),failed=int(p[3]),nf=int(p[4]),cps=float(p[5]),p50=float(p[6]),p95=float(p[7]),p99=float(p[8]))
    return out
for proc,d in [('load-linear-10','linear10'),('load-one-task','onetask')]:
    print('##',proc)
    data={r:summ(f'{R}/{r}/{d}/{proc}-summary.txt') for r in rounds}
    rates=sorted({k for v in data.values() for k in v},key=int)
    for rate in rates:
        for r in rounds:
            v=data[r].get(rate)
            if v:
                k6=open(f'{R}/{r}/{d}/{proc}-{rate}.k6.txt').read()
                m=re.search(r'http_req_failed\.+: ([\d.]+%)',k6)
                cpu=''
                cp=f'{R}/{r}/{d}/{proc}-{rate}.cpu.txt'
                if os.path.exists(cp):
                    c=dict(l.split()[:2] for l in open(cp).read().splitlines() if len(l.split())>=2)
                    cpu=f"core={c.get('fleans-core')} worker={c.get('fleans-worker')} total={c.get('total')}"
                print(f"{rate:>4} {r:9} cps={v['cps']:6.1f} p50={v['p50']:.3f} p95={v['p95']:.3f} p99={v['p99']:.3f} failed={v['failed']} nf={v['nf']} rej={m.group(1) if m else '?'} {cpu}")
print('## long-diverse')
for r in rounds:
    p=f'{R}/{r}/long-diverse.summary.json'
    if not os.path.exists(p): print(r,'-'); continue
    m=json.load(open(p))['metrics']
    g=lambda k:m[k].get('values',m[k])
    c=g('ld_completed'); e=g('ld_end_to_end'); en=g('ld_engine_duration')
    print(f"{r:9} completed={c['passes']} not={c['fails']} e2e med={e['med']:.0f} p95={e['p(95)']:.0f} engine med={en['med']:.0f} p95={en['p(95)']:.0f} path_mismatch={g('ld_path_mismatch')['passes']} inst_failed={g('ld_instance_failed')['passes']}")
for r in rounds:
    p=f'{R}/{r}/error-log-counts.txt'
    if os.path.exists(p): print(r, open(p).read().replace('\n',' '))
