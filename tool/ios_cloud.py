"""Build a signed iOS cloud client for a connected development device."""
import argparse
import plistlib
import subprocess
import tempfile
from pathlib import Path

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--env', choices=('dev', 'prod'), required=True)
    parser.add_argument('--plist', type=Path, required=True)
    parser.add_argument('--team', required=True)
    parser.add_argument('--encoded-app-id', required=True,
                        help='Encoded App ID from Firebase project settings for SMS redirects')
    parser.add_argument('--push', action='store_true')
    args = parser.parse_args()
    config = args.plist.resolve(strict=True)
    settings = plistlib.loads(config.read_bytes())
    bundle = settings['BUNDLE_ID']
    if not settings.get('DATABASE_URL') or not settings.get('PROJECT_ID'):
        parser.error('Download a Firebase iOS config with Realtime Database enabled')
    entry = 'lib/main_' + args.env + '.dart'
    command = ['flutter','build','ios','--release','--config-only','--no-codesign',
               '--dart-define=FOODPOINT_IOS_ENV=' + args.env, '-t', entry]
    with tempfile.TemporaryDirectory(dir=Path('ios').resolve()) as temp:
        info = plistlib.loads(Path('ios/Runner/Info.plist').read_bytes())
        info.setdefault('CFBundleURLTypes', []).append({
            'CFBundleTypeRole':'Editor','CFBundleURLSchemes':[args.encoded_app_id]})
        path = Path(temp) / 'CloudInfo.plist'
        path.write_bytes(plistlib.dumps(info))
        try:
            subprocess.run(command, check=True)
            build = ['xcodebuild','-workspace','ios/Runner.xcworkspace','-scheme','Runner',
                     '-configuration','Release','-destination','generic/platform=iOS',
                     'PRODUCT_BUNDLE_IDENTIFIER='+bundle, 'DEVELOPMENT_TEAM='+args.team,
                     'CODE_SIGN_STYLE=Automatic','-allowProvisioningUpdates',
                     'INFOPLIST_FILE='+str(path),'FOODPOINT_FIREBASE_PLIST='+str(config)]
            if args.push:
                build.append('CODE_SIGN_ENTITLEMENTS=Runner/Cloud.entitlements')
            subprocess.run(build+['build'], check=True)
        finally:
            subprocess.run(['flutter','build','ios','--config-only','--release',
                            '--no-codesign','--no-pub','-t','lib/main.dart'],check=True)

if __name__ == '__main__':
    main()
