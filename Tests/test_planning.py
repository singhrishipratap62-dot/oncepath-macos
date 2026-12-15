import copy
import sys
import unittest
from pathlib import Path

sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'scripts'))
from verify import read, ready, validate_waves
from plan import intersects


class PlanningChecks(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.tasks={t['id']:t for t in read('planning/tasks/registry.json')}
        cls.board=dict(default='planned',active={},authorized=[],blocked={},done={})
        cls.plans=read('planning/sprints/schedule.json')['plans']

    def test_authority_is_independent(self):
        available,authorized=ready(self.tasks,self.board)
        self.assertEqual(set(available),{'A01','A02','A03'})
        self.assertFalse(authorized)
        self.assertEqual(ready(self.tasks,dict(self.board,authorized=['A04']))[1],[])

    def test_premature_start(self):
        with self.assertRaises(ValueError):
            ready(self.tasks,dict(self.board,authorized=['A04'],active={'A04':'test'}))

    def test_ownership(self):
        self.assertTrue(intersects({'owned':['x/y']},{'owned':['x']}))
        self.assertFalse(intersects({'owned':['x/y']},{'owned':['x/y2']}))

    def test_invalid_schedule(self):
        invalid=copy.deepcopy(self.plans)
        invalid['Balanced']['stages'][0]['waves'][0]=['A04']
        with self.assertRaises(ValueError):
            validate_waves(self.tasks,invalid)

    def test_scope(self):
        defaults=read('config/example.json')
        for key in ('allowNetwork','allowBackground','allowUnconfirmedEffects','microphone',
                    'observeVerifiedRuns','rememberPreferences'):
            self.assertIs(defaults[key],False)

    def test_manifest_structure(self):
        cases=read('benchmarks/cases.json')
        self.assertEqual(len(set(c['id'] for c in cases['cases'])),10)
        self.assertEqual(len(set(c['id'] for c in cases['faults'])),10)
        for c in cases['cases']:
            self.assertTrue(set(c['sources'])<=set(cases['sources']))

    def test_review_dependencies(self):
        self.assertTrue({'A10','A07','A08'}<=set(self.tasks['G01']['dependencies']))
        self.assertIn('B09',self.tasks['B08']['dependencies'])
        self.assertTrue({'V04','V05'}<=set(self.tasks['V07']['dependencies']))
