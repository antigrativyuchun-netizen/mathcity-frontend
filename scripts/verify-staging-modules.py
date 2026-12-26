"""Compare visible module membership, grade and question totals to the offline app."""
import collections
import json
from pathlib import Path
import re
import subprocess

root = Path(__file__).resolve().parents[1]
doc = json.loads((root / "assets/data/guest_curriculum_v1.json").read_text())
expected = collections.defaultdict(set)
totals = collections.Counter()
for lesson in doc["lessons"]:
    key = lesson["id"]
    grade = lesson["grade"]
    module = lesson.get("moduleId")
    # Mirror GuestLocalLessons for the legacy course/lesson pairs.
    if not module and grade == 1:
        course = re.match(r"^course-g(\d+)-", lesson["courseId"])
        topic = re.match(r"^lesson-[gkt](\d+)-", key)
        if course and topic and course[1] == topic[1] and 2 <= int(topic[1]) <= 11:
            grade = int(topic[1])
    group = (grade, module or f"offline-grade-{grade}")
    expected[group].add(key)
    totals[group] += len(doc["questions"][key])

# Use only the staging publishable key and the same public reads as Edge.
# No session, answer key, service credentials or student records are needed.
probe = """
import {parseEnv} from 'node:util'
import {readFileSync} from 'node:fs'
const env=parseEnv(readFileSync('.env.local','utf8'))
const base='https://szloqepqhpaydjfjaedw.supabase.co'
if(env.SUPABASE_URL!==base || !env.SUPABASE_ANON_KEY?.startsWith('sb_publishable_')) process.exit(2)
async function rpc(name, body) {
  const res=await fetch(base+'/rest/v1/rpc/mathcity_v1_'+name,{
    method:'POST',redirect:'error',signal:AbortSignal.timeout(16000),
    headers:{apikey:env.SUPABASE_ANON_KEY,'content-type':'application/json'},
    body:JSON.stringify(body)
  })
  if(!res.ok) process.exit(3)
  return (await res.json()).data
}
const modules=await rpc('list_modules',{p_grade:null,p_module_id:null})
const rows=[]
for(const m of modules.filter(row=>!row.comingSoon)){
  const lessons=await rpc('module_lessons',{p_module_id:m.id})
  const ids=lessons.filter(l=>l.grade===m.grade && l.moduleId===m.id).map(l=>l.id)
  rows.push({grade:m.grade,id:m.id,lessons:m.lessonCount,questions:m.questionCount,ids})
}
console.log(JSON.stringify(rows))
"""
proc = subprocess.run(["node", "--input-type=module", "-e", probe], cwd=root,
                      capture_output=True, text=True, timeout=180)
if proc.returncode:
    raise SystemExit("BLOCKED · staging read failed")
rows = json.loads(proc.stdout)
found = {(r["grade"], r["id"]): r for r in rows}
failed = 0
for group in sorted(set(found) | set(expected)):
    row = found.get(group, {})
    ids = row.get("ids", [])
    if (set(ids) != expected[group] or len(ids) != len(expected[group])
            or row.get("lessons") != len(ids) or row.get("questions") != totals[group]):
        print("FAIL", group[1], "app", len(expected[group]), "staging", len(ids),
              "questions", totals[group], row.get("questions"))
        failed += 1
print("Visible modules", len(rows), "lessons", sum(len(r["ids"]) for r in rows),
      "different groups", failed)
if failed or len(rows) != len(expected):
    raise SystemExit(1)
