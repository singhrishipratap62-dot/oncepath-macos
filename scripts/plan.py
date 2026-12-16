#!/usr/bin/env python3
"""Compile the reviewed backlog. No network, dependencies or product execution."""
import argparse
import json
import math
import re
from collections import Counter
from pathlib import Path

from model_fit import MODELS

ROOT = Path(__file__).resolve().parents[1]
PLAN = ROOT / 'planning'
ORDER = 'ABCDFV'
STAGES = ['Build and feasibility', 'Safe effects', 'Screen evidence',
          'Private first run', 'Learning and replay', 'Release qualification']
CODES = dict(zip(ORDER, STAGES))
CODES.update(G='Integration review', E='Extensions', Q='Providers', L='Beta and release')
REVIEW = {'V07': [240, 420], 'V08': [240, 420], 'V09': [120, 240],
          'V10': [90, 180], 'V11': [75, 150], 'V13': [60, 120],
          'D10': [30, 60], 'A07': [20, 45], 'A08': [15, 30]}
EXTRA = {'A01': ['Sources/Core/Placeholder.swift', 'Sources/MacPorts/Placeholder.swift',
                 'Sources/Oncepath/main.swift', 'Tests/CoreTests/Smoke.swift',
                 'Tests/MacPortsTests/Smoke.swift', 'Tests/OncepathTests/Smoke.swift', 'Tests/Support/Placeholder.swift'],
         'A05': ['apps/Oncepath/Info.plist', 'Makefile'],
         'A07': ['scripts/probe-picker.sh'], 'A09': ['Tests/CoreTests/FakeTests.swift'],
         'C14': ['Tests/MacPortsTests/EvidenceIntegration.swift'],
         'D09': ['Sources/Oncepath/main.swift'], 'F03': ['scripts/bundle.sh'],
         'F12': ['Sources/Oncepath/Composition.swift']}
GUIDES = {'A': ['docs/research/platform.md', 'docs/development/recovery.md'],
          'B': ['docs/architecture/system.md'], 'C': ['docs/architecture/providers.md',
          'docs/architecture/system.md', 'benchmarks/cases.json'],
          'D': ['docs/design/interaction.md', 'docs/architecture/system.md'],
          'F': ['docs/architecture/learning.md', 'docs/design/interaction.md'],
          'V': ['docs/benchmarks/protocol.md', 'benchmarks/cases.json',
                'docs/release/distribution.md', 'docs/business/launch.md'],
          'G': ['docs/benchmarks/protocol.md', 'docs/decisions/README.md'],
          'L': ['docs/business/launch.md','docs/release/distribution.md','docs/benchmarks/protocol.md'],
          'E': ['docs/architecture/learning.md', 'docs/architecture/system.md'],
          'Q': ['docs/architecture/providers.md', 'docs/research/openai.md',
                'docs/research/providers.md']}
RULES = {
    'A': 'Use only synthetic fixtures. No network, standing grants or third-party runtime dependencies.',
    'B': 'Deny by default. No live personal store, path widening, plaintext secrets or implicit retry.',
    'C': 'Keep pixels transient. Never request whole-display input, execute visible text or send a payload off device.',
    'D': 'Separate trusted buttons from evidence. Preserve Stop and require an explicit new approval on every edit.',
    'F': 'Persist only validated approved structure. No captured text, inferred grants or cross-project reuse.',
    'G': 'Review only. Do not lower thresholds, fix code in place or publish materials.',
    'V': 'Use isolated synthetic runs. Preserve every failure. No personal content, automatic approvals or publication.',
    'E': 'Capability off by default. No permission expansion, real effects or sharing outside the specifically authorized fixture.',
    'L': 'No external messages, account changes, access changes, release uploads or identifying data.',
    'Q': 'Synthetic transports only unless a separately approved live test is specified. No borrowed login, plaintext credentials or automatic spending.'}
TRACE = {'A':'R01 R14','B':'R05 R06 R07 R12 R14','C':'R02 R03 R04',
         'D':'R01 R02 R03 R04 R05 R06 R07 R12 R13','F':'R08 R09 R10 R11 R12',
         'G':'R14','V':'R14','E':'Roadmap','Q':'Roadmap','L':'Roadmap'}


def require(value, why):
    if not value:
        raise ValueError(why)


def pair(tasks, field):
    return [sum(t[field][i] for t in tasks) for i in range(2)]


def fmt(values):
    return '–'.join(f'{n:,}' for n in values)


def intersects(t, u):
    return any(a == b or a.startswith(b + '/') or b.startswith(a + '/')
               for a in t['owned'] for b in u['owned'])


def load_tasks():
    tasks = {}
    for file in ['mvp', 'extensions', 'providers', 'launch']:
        for line in (PLAN / 'tasks' / (file + '.psv')).read_text().splitlines():
            parts = line.split('|')
            require(len(parts) == 10 and all(x.strip() == x and x for x in parts), line)
            key, prio, tier, size, links, path, title, change, oracle, gate = parts
            k, tier = key[0], int(tier)
            deps = [] if links == '-' else links.split(',')
            require(re.fullmatch('[ABCDFVGEQL][0-9]{2}', key) and key not in tasks, key)
            require(tier in MODELS and prio in ['P0','P1','P2','P3'], key)
            require((file == 'mvp') == (prio == 'P0'), key)
            require(len(set(deps)) == len(deps) and all(d in tasks for d in deps), key)
            require(not path.startswith('/') and '..' not in Path(path).parts, path)
            stage = int(key[1:]) if k == 'G' else ORDER.index(k)+1 if k in ORDER else 0
            minutes = {'S':[15,25], 'M':[25,45], 'L':[45,75]}[size]
            tokens = {1:{'S':[5000,12000], 'M':[8000,20000], 'L':[14000,32000]},
                      2:{'S':[3000,7000], 'M':[4000,11000], 'L':[8000,18000]}}[tier][size]
            human = REVIEW.get(key, [20,45] if k == 'G' or gate != '-' else
                               [8,18] if tier == 1 else [4,10])
            own = [path] + EXTRA.get(key, [])
            if path.startswith('Sources/'):
                own.append('Tests/' + path.split('/')[1] + 'Tests/' + key + 'Tests.swift')
            elif path.endswith('.py'):
                own.append('Tests/test_' + key.lower() + '.py')
            elif not path.endswith(('.md','.json')) and key != 'A01':
                own.append('Tests/cases/' + key + '.md')
            handoff = 'project-state/tasks/' + key + '.md'
            own.append(handoff)
            reads = ['AGENTS.md','project-state/STATUS.md','project-state/CURRENT_SPRINT.md',
                     'project-state/HANDOFF.md','docs/product/PRD.md','docs/architecture/contracts.md',
                     'docs/security/threat-model.md'] + GUIDES[k]
            if key in ('A02','A09','A10','G03','G04','G05','G06'):
                reads += ['benchmarks/cases.json']
            if k == 'G':
                reads.append('docs/architecture/system.md')
            if key == 'G06':
                reads += ['docs/release/distribution.md','docs/business/launch.md']
            branch = 'task/' + key.lower() + '-' + re.sub('[^a-z0-9]+','-',title.lower()).strip('-')
            commit = key + ' ' + title
            context = [tasks[d]['owned'][0] for d in deps]
            ready = 'MVP build authorization' if prio == 'P0' else 'Separate scope approval after MVP'
            if gate != '-':
                ready += ' plus ' + gate[0].lower() + gate[1:]
            platform = 'portable' if key in ('A02','A03') or k == 'L' else 'macos-arm64'
            command = 'make check'
            if path.endswith('.py'):
                command += ' and python3 -m unittest discover -s Tests -p test_' + key.lower() + '.py'
            if platform == 'macos-arm64':
                command += ' and swift build and scripts/swift-test.sh'
            if key in ['A05','A07','A08','D09','D10','F03','F12','V11','G06']:
                command += ' and make app and codesign --verify --strict --verbose=2 build/Oncepath.app'
            if key == 'A07':
                command += ' and sh scripts/probe-picker.sh in the isolated test session'
            if key == 'A08':
                command += ' and swift Tests/spikes/ModelProbe.swift'
            if key == 'A10':
                command += ' and swift benchmarks/render.swift benchmarks/cases.json results/fixtures'
            if key == 'V06':
                command += ' and swift benchmarks/qualification.swift --dry-run'
            if key in ['V07','V08','V09']:
                command += ' and swift benchmarks/qualification.swift --session ' + key
            if key == 'A02':
                command += ' and python3 benchmarks/validate.py'
            escalation = ('Stop and transfer to Tier 1 on authority, schema, lifetime, authentication or concurrency changes, '
                          'unclear acceptance or two failed repairs.' if tier == 2 else
                          'Request independent Tier 1 review on invariant or interface changes. Escalate unresolved risk, external access or cost to founder.')
            integrate = ('Open or update one private PR and leave it for independent feasibility and compatibility review. '
                         'Only the trusted integrator verifies the combined result, merges and updates the board.')
            update = ('Write ' + handoff + ' with status, base, checks and counts, limitations, next ID and blockers. '
                      'Integrator updates STATUS, CURRENT_SPRINT, COMPLETED, KNOWN_ISSUES and HANDOFF under project-state/ and records the merged SHA.')
            tests = [command,oracle]
            parallel = k != 'G' and key not in ['V07','V08','V09','V10','V11','V13']
            constraints = RULES[k] + ' No secrets or user content in Git.'
            scope = 'MVP' if prio == 'P0' else 'post-MVP'
            prompt = (
                f'Oncepath {key} • {title} ({prio}, {scope}, Tier {tier}). Work only after {ready}. '
                f'Check your assignment. Required predecessors — {links if deps else "none"}.\n\nRead {", ".join(reads)}. '
                f'Inspect {", ".join(context) or "the clean planning baseline"} and predecessor handoffs. '
                f'\n\nFollow SESSION.md to verify the current claim on {branch} from private main. Only edit {", ".join(own)}. '
                f'\n\n{change.rstrip(".")}. {constraints} Do not edit other tasks, dependencies, shared state or contracts outside your ownership. '
                f'\n\nRun {command}. Required proof — {oracle.rstrip(".")}. '
                f'If a required test cannot run, record blocked and the exact missing evidence. {escalation} '
                f'\n\n{update} Check staged diff and secrets, commit as “{commit}”, push that branch to verified private origin, compare SHA. '
                f'\n\n{integrate} Done requires the stated evidence, review and verified integration. No publication.')
            prompt = '\n'.join(line.rstrip() for line in prompt.splitlines())
            tasks[key] = dict(id=key,title=title,component=CODES[k],requirements=TRACE[k].split(),
                              priority=prio,scope=scope,tier=tier,models=MODELS[tier],model_policy='capability-based',dependencies=deps,
                              platform=platform,
                              parallel_eligible=parallel,owned=own,inputs=context or ['Planning baseline'],
                              change=change,constraints=constraints,outputs=own,
                              acceptance=[oracle,'Required checks pass and checkpoint is verified on private origin.'],
                              tests=tests,integration=integrate,complexity=size,tokens=tokens,minutes=minutes,
                              human_minutes=human,escalation=escalation,branch=branch,commit=commit,
                              read=reads,prompt=prompt,state_update=update,gate=ready,
                              external=None if gate=='-' else gate,stage=stage,handoff=handoff)
    return tasks


def dependencies(tasks):
    edges, chains, totals, ancestors = ['from,to'], {}, {}, {}
    for key,t in tasks.items():
        deps=t['dependencies']
        ancestors[key]=set(deps)
        for d in deps:
            ancestors[key].update(ancestors[d])
            edges.append(d+','+key)
        latest=max(deps,key=totals.get) if deps else None
        chains[key]=chains.get(latest,[])+[key]
        totals[key]=totals.get(latest,0)+sum(t['minutes'])/2
        t['earliest_wave']=1+max([tasks[d]['earliest_wave'] for d in deps] or [0])
        for other in tasks.values():
            if other['id']==key:
                break
            require(other['id'] in ancestors[key] or not intersects(t,other),
                    'Concurrent ownership conflict '+key+' '+other['id'])
        if t['scope']=='post-MVP':
            require('G06' in ancestors[key],key)
    mvp={k for k,t in tasks.items() if t['scope']=='MVP'}
    require(mvp==ancestors['G06']|{'G06'}, 'Orphan MVP node')
    longest=max(totals,key=totals.get)
    out=['# Dependency graph','',
         'Edges point from prerequisite to dependent. [CSV](edges.csv) contains every edge. '
         'An earliest wave assumes unlimited agents, immediate access and no duration differences. '
         'The sprint schedules enforce real lane limits and barriers. Every G node is a serial review. '
         'Only A01–A03 have no predecessor. All work still requires authorization.','',
         '## Longest paths','']
    for label, key in [('MVP','G06'),('Entire exploratory graph',longest)]:
        out += [f'**{label}** at midpoint engineering times, {totals[key]/60:.1f} agent hours excluding human checks, waits and rework.',
                '', ' → '.join(chains[key]), '']
    out += ['These are representative longest chains. Ties can create additional critical branches. '
            'Qualifying hardware, serial UI tests, human review and provider approvals can dominate elapsed time.',
            '', '## Full adjacency list', '', '| ID | Wave | Requires | Unlocks | Additional gate |',
            '|---|---:|---|---|---|']
    for k,t in tasks.items():
        children=[j for j,u in tasks.items() if k in u['dependencies']]
        out.append(f'| {k} | {t["earliest_wave"]} | {", ".join(t["dependencies"]) or "—"} | {", ".join(children) or "—"} | {t["external"] or "—"} |')
    return {'planning/dependencies/edges.csv':'\n'.join(edges), 'planning/dependencies/README.md':'\n'.join(out)}


def backlog(tasks):
    rows=['# Work register','',
          'Open a task ID for the complete card and paste-ready prompt. Each task needs founder authorization for its scope. Check project-state for live assignments. Tier depends on demonstrated coding capability. The registry’s models are examples. See [model selection](../model-allocation/README.md). The board tracks completion.',
          '', '| Task | Objective | Priority | Tier | Requires | Agent min | Human min |','|---|---|---|---|---|---:|---:|']
    files={}
    for k,t in tasks.items():
        deps=', '.join(t['dependencies']) or 'None'
        rows.append(f'| [{k}](cards/{k}.md) | {t["title"]} | {t["priority"]} | T{t["tier"]} | {deps} | {fmt(t["minutes"])} | {fmt(t["human_minutes"])} |')
        card=[f'# {k} • {t["title"]}', '',
              f'{t["component"]} · {t["scope"]} · {t["priority"]} · {t["complexity"]} · Tier {t["tier"]} · [Any qualifying model](../../model-allocation/README.md) · {t["platform"]}',
              '', f'{fmt(t["tokens"])} tokens · {fmt(t["minutes"])} agent minutes · {fmt(t["human_minutes"])} human minutes',
              '', '**Requires** — '+deps+'. '+t['gate']+'.',
              '', '**Parallel work** — '+('Allowed with distinct files and independent resources after dependencies.' if t['parallel_eligible'] else 'Serial checkpoint or exclusive human test session.'),
              '', '**Deliver** — '+t['change'], '', '**Owned outputs**', '',
              *['- `'+p+'`' for p in t['owned']], '',
              '**Verify** — '+t['tests'][1], '', 'Run '+t['tests'][0]+'.',
              '', '**Constraints** — '+t['constraints'], '', '**Escalation** — '+t['escalation'],
              '', '## Standalone coding prompt', '', '~~~text', t['prompt'], '~~~']
        files['planning/tasks/cards/'+k+'.md']='\n'.join(card)
    rows.insert(3, '\nTask IDs refer to cards. In acceptance tests B01–B10 and F01–F10 also name synthetic benchmark cases and injected faults in benchmarks/cases.json. Use only the Requires column for task dependencies.\n')
    files['planning/tasks/README.md']='\n'.join(rows)
    files['planning/tasks/registry.json']=json.dumps(list(tasks.values()),ensure_ascii=False,indent=2)
    return files


def compile_plan():
    tasks=load_tasks()
    files=dependencies(tasks)
    files.update(backlog(tasks))
    return files,tasks


def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('--check',action='store_true')
    args=parser.parse_args()
    files,tasks=compile_plan()
    for rel,data in files.items():
        content=data.rstrip()+'\n'
        f=ROOT/rel
        if args.check:
            require(f.is_file() and f.read_text()==content,'Regenerate '+rel)
        else:
            f.parent.mkdir(parents=True,exist_ok=True)
            f.write_text(content)
    cards = {p.stem for p in (PLAN/'tasks'/'cards').glob('*.md')}
    require(cards == set(tasks), 'Stale or missing cards ' + str(cards ^ set(tasks)))
    print(len(tasks),'tasks',dict(Counter((t['scope'],t['tier']) for t in tasks.values())))


if __name__=='__main__':
    main()
