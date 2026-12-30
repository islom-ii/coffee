"""Copy Android Firebase client configurations without printing credentials."""
from pathlib import Path
import argparse,json,shutil
parser=argparse.ArgumentParser()
for f in ['dev','prod']:parser.add_argument('--'+f,type=Path,required=True)
args=parser.parse_args()
ids={}
projects=set()
for env,src in vars(args).items():
    data=json.loads(src.read_text())
    projects.add(data['project_info']['project_id'])
    apps={c['client_info']['android_client_info']['package_name'] for c in data['client']}
    if len(apps)!=1:raise SystemExit(env+' must have one Android package')
    ids[env]=apps.pop()
if len(projects)!=2 or len(set(ids.values()))!=2:
    raise SystemExit('Expected two independent projects and package IDs')
for env,src in vars(args).items():
    dest=Path('android/app/src')/env/'google-services.json'
    if src.resolve()!=dest.resolve():shutil.copyfile(src,dest)
Path('android/app-ids.properties').write_text(''.join(f'{env}={app}\n' for env,app in ids.items()))
