#!/usr/bin/env python3
"""Build conservative, balanced and aggressive barrier schedules from one graph."""
import argparse
import json
import math

from plan import PLAN, STAGES, compile_plan, fmt, intersects, pair, require

SCENARIOS = [
    ('Conservative', 1, 4, 45000, 'Quota resets and serial context switching dominate. Preserve a checkpoint after each card.'),
    ('Balanced', 2, 6, 115000, 'Prefer separate model quotas. One developer can run a bounded second lane while reviewing the first. Close the lane on review backlog.'),
    ('Aggressive', 3, 8, 210000, 'Only use with proven quota headroom. Shared hardware, review queues and slow platform probes can erase most savings. Keep one integrator.')]
OBJECTIVES = [
    'Confirm local build, typed boundaries, signed window identity and offline model eligibility.',
    'Prove permission, storage, stop and crash invariants before wiring visible effects.',
    'Produce grounded evidence and deterministic labeled replay candidates from synthetic images.',
    'Exercise a private file and picker demo, safe refusal, correction and Stop. No learning claim yet.',
    'Save a verified procedure and adapt to new evidence with visible scoped memory. Demonstrate a safe refusal.',
    'Measure both hardware profiles, compare repeat work and review recovery. Decide private readiness.']


def schedule(tasks, lanes):
    pending = [v for v in tasks.values() if v['scope']=='MVP']
    done = set()
    waves = []
    while pending:
        batch = []
        for t in pending:
            if not set(t['dependencies']) <= done:
                continue
            if batch and (not t['parallel_eligible'] or any(intersects(t,b) for b in batch)):
                continue
            if t['external'] and any(b['external'] for b in batch):
                continue
            batch.append(t)
            if not t['parallel_eligible'] or len(batch) == lanes:
                break
        require(batch and len({t['stage'] for t in batch}) == 1, 'Bad wave')
        waves.append(batch)
        for t in batch:
            pending.remove(t)
            done.add(t['id'])
    return waves


def estimates(ts):
    return dict(tasks=len(ts),tier1=sum(t['tier']==1 for t in ts),
                tier2=sum(t['tier']==2 for t in ts),tokens=pair(ts,'tokens'),
                agent_minutes=pair(ts,'minutes'),human_minutes=pair(ts,'human_minutes'))


def hours(values):
    return fmt([round(n/60,1) for n in values])


def generate():
    _,tasks = compile_plan()
    totals = {key:estimates([t for t in tasks.values() if t['scope']==key]) for key in ['MVP','post-MVP']}
    totals['all'] = estimates(list(tasks.values()))
    lines = ['# Three paths to the same release gates','',
             '**Recommend Balanced** if two already authorized tools fit the observed quotas. Start with A01 and A02 in separate branches. Run A03 next and protect the interface review. If limits bind, continue with Conservative. No paid capacity or automatic upgrades.',
             '', 'All ranges are planning assumptions for active workdays after approval. No person, model subscription, quota, second Mac or shipping date is guaranteed. Sprint numbers denote exit gates, not weeks.',
             '', '| Work | Cards | Tier 1 / 2 | Nominal tokens | Agent hours | Human hours |',
             '|---|---:|---:|---:|---:|---:|']
    for key,r in totals.items():
        lines.append(f'| {key} | {r["tasks"]} | {r["tier1"]} / {r["tier2"]} | {fmt(r["tokens"])} | {hours(r["agent_minutes"])} | {hours(r["human_minutes"])} |')
    lines += ['', '| Plan | Agents | Assumed active hours/day | Token capacity/day | G04 first run | G05 saved replay | G06 qualified candidate |',
              '|---|---:|---:|---:|---:|---:|---:|']
    snapshots={}
    details=[]
    for name,cap,day,quota,risk in SCENARIOS:
        waves=schedule(tasks, cap)
        costs=[0,0]
        demand=[0,0]
        stages=[]
        details += ['', '## '+name, '',risk, '',
                    'Rows are sequential. Inside a row, cards joined by + may run together on disjoint branches. Wait for every predecessor, resource and manual gate. Merge in listed order. Tier numbers appear after each ID. Token figures and human minutes below are nominal for that sprint. Days are cumulative with reserve.',
                    '', '| Sprint and exit | Waves in order | Tokens | Human min | Days through exit |',
                    '|---|---|---:|---:|---:|']
        for s,title in enumerate(STAGES,1):
            groups=[w for w in waves if w[0]['stage']==s]
            cards=[t for w in groups for t in w]
            cost=estimates(cards)
            days=[]
            for i,reserve in enumerate([1.2,1.5]):
                effort=sum(max(t['minutes'][i] for t in w) for w in groups)
                costs[i]+=effort+cost['human_minutes'][i]+5*len(cards)
                demand[i]+=cost['tokens'][i]
                days.append(math.ceil(max(costs[i]/(day*60),demand[i]/quota)*reserve))
            stages.append(dict(stage=s,days=days,waves=[[t['id'] for t in w] for w in groups],**cost))
            text=' → '.join(' + '.join(t['id']+' T'+str(t['tier']) for t in w) for w in groups)
            details.append(f'| {s}. {title} | {text} | {fmt(cost["tokens"])} | {fmt(cost["human_minutes"])} | {fmt(days)} |')
        snapshots[name]=dict(lanes=cap,active_hours=day,assumed_daily_tokens=quota,stages=stages)
        lines.append(f'| {name} | {cap} | {day} | {quota:,} | '+ ' | '.join(fmt(s['days']) for s in stages[3:])+' |')
    lines+=['','## What each gate proves','']
    for i,obj in enumerate(OBJECTIVES,1):
        gate=tasks['G0'+str(i)]
        lines += [f'{i}. **{STAGES[i-1]}** — {obj} {gate["tests"][1]}.']
    budget=[math.ceil(a*b) for a,b in zip(totals['MVP']['tokens'],[1.2,1.5])]
    lines += ['', '## Estimation method','',
              'The model sums the slowest engineering card in each wave, adds all human checks serially and five minutes per integration. Divide by available hours. Also divide token demand by assumed daily capacity. Use the slower constraint and round up after 20% low or 50% high reserve for repair, coordination and reruns. No overlap credit for human checks. Changes requiring repeated qualification or calendar waits for hardware and approval can extend the range.',
              '', 'MVP coding budget with reserve is **'+fmt(budget)+' input plus output tokens**. Nominal counts exclude planning, runtime inference and extra reviews. A medium card assumes a focused context, one patch and a local test round. Larger changes include failure investigation. Human time for V07–V11 explicitly allows multiple test sessions. These are estimates, not measured consumption. Provider allowances can be time or model weighted. Token totals cannot prove a plan will cover the workload.',
              '', 'One week of pilot observation follows a separately approved invitation. Do not infer permission to publish from G06. If hardware, authorization or quota is unavailable, preserve the blocked card, take only independent tasks and reforecast. Record actual minutes and quota per task before changing the assumptions.',
              '', 'See the [graph](../dependencies/README.md) for additional gates and the [cards](../tasks/README.md) for owned files, exact tests and founder actions.']+details
    return {'README.md':'\n'.join(lines),'schedule.json':json.dumps(dict(totals=totals,plans=snapshots),indent=2)}


if __name__=='__main__':
    parser=argparse.ArgumentParser()
    parser.add_argument('--check',action='store_true')
    args=parser.parse_args()
    for filename,content in generate().items():
        dest=PLAN/'sprints'/filename
        if args.check:
            require(dest.read_text()==content+'\n', 'Regenerate schedules')
        else:
            dest.parent.mkdir(parents=True,exist_ok=True)
            dest.write_text(content+'\n')
    print('Checked three schedules')
