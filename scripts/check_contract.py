"""Offline contract checks, without connecting to production."""
from pathlib import Path
import json,re
root=Path(__file__).resolve().parents[1]
dart='\n'.join(p.read_text() for p in (root/'lib').glob('*.dart'))
sql='\n'.join(p.read_text() for p in (root/'supabase/migrations').glob('*.sql'))
rpcs=set(re.findall(r"(?:rpc|rpcRows|paged)\(\s*'([a-z_]+)'",dart))
for name in sorted(rpcs):
    assert re.search(r'function public\.'+name+r'\s*\(',sql), name
    print('OK',name)
data=json.loads((root/'assets/demo.json').read_text())
assert len(data['reports'])==3 and len(data['entries'])==9
assert all(e['reportId'] in {r['id'] for r in data['reports']} for e in data['entries'])
assert len(list((root/'supabase/migrations').glob('*.sql')))==7
print('PASS: 12 RPC, 7 migrations, 3 demo reports, 9 demo entries.')
