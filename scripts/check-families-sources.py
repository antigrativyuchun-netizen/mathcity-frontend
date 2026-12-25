"""Inventory Dart entry-point reachability and check Families navigation."""
import re
from pathlib import Path

root = Path(__file__).resolve().parents[1]
lib = root / 'lib'
files = set(lib.rglob('*.dart'))
edges = {}
for source in files:
    text = source.read_text()
    edges[source] = set()
    for statement in re.findall(r"^\s*(?:import|export|part)\s+([^;]+);", text, re.M):
        for uri in re.findall(r"""['"]([^'"]+\.dart)['"]""", statement):
            if uri.startswith('package:mathcity_ai/'):
                target = lib / uri.split('/', 1)[1]
            elif ':' not in uri:
                target = (source.parent / uri).resolve()
            else:
                continue
            assert target.is_file(), (source.name,uri,target)
            edges[source].add(target)

def reachable(roots):
    seen = set()
    stack = list(roots)
    while stack:
        item = stack.pop()
        if item not in seen:
            seen.add(item)
            stack.extend(edges.get(item, ()))
    return seen

app = reachable([lib / 'main.dart'])
print('Dart files', len(files), 'entry graph including conditional branches', len(app))
print('Review only (outside main graph)', len(files-app))
for entry in sorted(files - app):
    print(entry.relative_to(lib))
router = (lib / 'app/router.dart').read_text()
policy = (lib / 'core/config/families_policy.dart').read_text()
for name in ('home', 'lessons', 'leaderboard', 'profile', 'exercise', 'daily-tasks'):
    assert "path: '/kids/" + name + "'" in router
assert 'path: FamiliesPolicy.tab' in router and ": '/kids/practice'" in policy
assert 'kDebugMode &&' in policy and 'if (FamiliesPolicy.previewTutor) GoRoute(' in router
for path in (lib / 'features/home').rglob('*.dart'):
    assert not re.search(r"""(?:go|push)\(['"]/(?:teen|kids)/ai-tutor""", path.read_text())
manifest = (root / 'android/app/src/main/AndroidManifest.xml').read_text()
assert 'android.speech.RecognitionService' not in manifest
assert 'TTS_SERVICE' not in manifest
assert not list((root / 'android/app/src/play').rglob('LocalTutorSpeech.kt'))
print('Families routes and Android source set OK')
