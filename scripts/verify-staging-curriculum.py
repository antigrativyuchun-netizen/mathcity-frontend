"""Compare the bundled test and practice questions with staging. Read only."""
import json
from pathlib import Path
import subprocess

root = Path(__file__).resolve().parents[1]
bundle = json.loads((root / 'assets/data/guest_curriculum_v1.json').read_text())
reference = 'szloqepqhpaydjfjaedw'
query = '''
select id,"lessonId" lesson, kind, prompt, "optionsJson"::jsonb choices,
       "correctAnswer" as solution
from public.questions order by id
'''
proc = subprocess.run(
    ['supabase', 'db', 'query', '--remote=' + reference, '--read-only',
     '--log-level', 'none', '-o', 'json', query],
    capture_output=True, text=True, timeout=90, cwd=root,
)
if proc.returncode:
    raise SystemExit('BLOCKED · staging read failed')
rows = json.loads(proc.stdout)['rows']
remote = {row['id']: row for row in rows}
expected = {}
for lesson, items in bundle['questions'].items():
    for item in items:
        key = item['id']
        assert key not in expected and item['a'] in item['o']
        expected[key] = dict(id=key, lesson=lesson, kind=item['k'],
                             prompt=item['p'], choices=item['o'], solution=item['a'])
assert set(bundle['questions']) == {item['id'] for item in bundle['lessons']}
assert len(remote) == len(rows)
diff = sum(remote.get(key) != item for key, item in expected.items())
extra = len(remote.keys() - expected.keys())
print('lessons', len(bundle['questions']), 'questions', len(rows),
      'missing or changed', diff, 'extra', extra)
if diff or extra:
    raise SystemExit(1)
