#!/usr/bin/env python3
"""Local, dependency-free planning checks. This does not authorize execution."""
import argparse
import json
import re
import subprocess
from pathlib import Path
from plan import ROOT, require


def read(rel):
    return json.loads((ROOT / rel).read_text())


def ready(tasks, board):
    ids=set(tasks)
    require(board['default']=='planned', 'Unknown default')
    allowed, active, blocked, done = [set(board[k]) for k in ('authorized','active','blocked','done')]
    require((allowed | active | blocked | done) <= ids,'Unknown board ID')
    require(active <= allowed and not (active & blocked or (allowed | blocked) & done), 'Inconsistent assignments')
    for k, reason in board.get('escalated', {}).items():
        require(k in allowed and tasks[k]['tier']==2 and isinstance(reason,str) and reason.strip(),
                'Escalations require an authorized Tier 2 card and a reason')
    for k in active | done:
        require(set(tasks[k]['dependencies']) <= done, 'Premature assignment '+k)
    eligible=[k for k,t in tasks.items() if k not in (active|blocked|done) and set(t['dependencies']) <= done]
    return eligible,[k for k in eligible if k in allowed]


def validate_waves(tasks,plans):
    mvp={k for k,t in tasks.items() if t['scope']=='MVP'}
    require(set(plans)=={'Conservative','Balanced','Aggressive'}, 'Schedules')
    for name,plan in plans.items():
        seen=set()
        require(len(plan['stages'])==6,name)
        for sprint in plan['stages']:
            for wave in sprint['waves']:
                require(len(wave)==len(set(wave)) and 0<len(wave)<=plan['lanes'],name)
                require(sum(bool(tasks[k]['external']) for k in wave)<=1, 'Shared operator')
                for k in wave:
                    t=tasks[k]
                    require(k not in seen and set(t['dependencies']) <= seen,k)
                    require(t['stage']==sprint['stage'] and (len(wave)==1 or t['parallel_eligible']), k)
                seen.update(wave)
        require(seen==mvp,name)


def verify():
    tasks={t['id']:t for t in read('planning/tasks/registry.json')}
    board=read('project-state/board.json')
    eligible,authorized=ready(tasks,board)
    for k,sha in board['done'].items():
        require(re.fullmatch('[a-f0-9]{40}',sha) and (ROOT/tasks[k]['handoff']).is_file(),k)
    if args.next:
        print('Dependency-ready:',', '.join(eligible) or 'none')
        print('Authorized and unassigned:',', '.join(authorized) or 'none')
        return
    validate_waves(tasks,read('planning/sprints/schedule.json')['plans'])
    for k,t in tasks.items():
        require(t['tier'] in [1,2] and t['prompt'] and t['models'], k)
        require(t['platform'] in ('portable', 'macos-arm64'), k)
        require(t['model_policy']=='capability-based' and 'SESSION.md' in t['prompt'], k)
        require(all((ROOT/r).is_file() and r in t['prompt'] for r in t['read']), k)
        require(all(p in t['prompt'] for p in t['owned']+t['tests']), k)
        require(all(0<a<=b for a,b in [t['tokens'],t['minutes'],t['human_minutes']]), k)
    paths=subprocess.check_output(['git','ls-files','-co','--exclude-standard','-z'],cwd=ROOT).decode().split('\0')
    links=0
    for p in paths:
        if not p:
            continue
        require(not re.search(r'(^|/)(?:\.env(?:\..*)?|auth\.json|private|captures|memories|logs|personal|runtime)(?:/|$)|\.(?:p12|key|pem|sqlite|log)$',p,re.I), 'Forbidden path '+p)
        f=ROOT/p
        if not f.is_file() or f.is_symlink():
            continue
        if f.suffix=='.json':
            read(p)
        if f.suffix=='.md':
            for target in re.findall(r'\]\(([^)\s]+)\)',f.read_text()):
                if target.startswith(('https://','http://','#','mailto:')):
                    continue
                path=(f.parent / target.split('#')[0]).resolve()
                require(ROOT in path.parents and path.exists(), p+' broken link '+target)
                links+=1
    print('Verified',links,'local links, task prompts, ownership references, state, JSON and schedules')


if __name__=='__main__':
    parser=argparse.ArgumentParser()
    parser.add_argument('--next',action='store_true')
    args=parser.parse_args()
    verify()
