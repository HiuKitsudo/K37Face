"""Check the three build variants against the embedded public release contract."""
import json
import plistlib
import re
from pathlib import Path
root=Path(__file__).resolve().parents[1]
read=lambda path:(root/path).read_text('utf8')
meta=json.loads(read('FK3VN-version.json'))
v=meta['version']
assert re.fullmatch(r'[0-9]+(?:\.[0-9]+){2}',v)
assert meta['package']=='com.kitsudo.fk3vn' and meta['changelog'].strip()
assert f'Version: {v}\n' in read('control') and f'@"{v}"' in read('Makefile')
for name in ('FK3VN','FK3VNPlus'):
    data=plistlib.loads((root/f'layout/Library/Application Support/{name}.bundle/Info.plist').read_bytes())
    assert data['CFBundleVersion']==data['CFBundleShortVersionString']==v
src=read('Plus/Core/FK3VNUpdates.m')
ui=read('FK3VNSettingsViewController.mm')
util=read('FK3VNUIUtils.m')
assert 'https://api.github.com/repos/HiuKitsudo/FK3VN/releases/latest' in src
assert 'https://raw.githubusercontent.com/HiuKitsudo/FK3VN/main/FK3VN-version.json' in src
assert 'FK19Due(24,last,now)' in src and 'if (checking) return;' in src
assert 'FK3VNCheckIfDue();' in read('Plus/Core/FK19Services.m')
assert 'FK3VNCheckNow(self)' in ui and ui.count('[self showUpdateDot:cell]')==2
assert 'n_feedurl' not in ui and 'fk19.feedURL' not in src
for name in ('FK3VN-%@-Rootless.deb','FK3VN-%@-RootHide.deb','FK3VN.dylib'):
    assert name in src
    assert name.replace('%@',v) in read('README.md')
for key in ('tag_name','draft','prerelease','browser_download_url','body','assets','version','changelog'):
    assert '@"'+key+'"' in src
assert 'isEqual:link' in src and 'HTTPShouldSetCookies=NO' in src and 'URLCredentialStorage=nil' in src
assert 'UIApplicationDidEnterBackgroundNotification' in util
assert util.count('exit(EXIT_SUCCESS)')==1
assert util.index('app.applicationState!=UIApplicationStateBackground') < util.index('exit(EXIT_SUCCESS)')
quit=ui.split('- (void)askToQuit {')[1].split('- (void)openMenuItem:')[0]
assert quit.count('[alert addAction:')==2 and 'UIAlertControllerStyleAlert' in quit
assert 'FK3VNLicense.inc' in read('FK3VNAboutViewController.mm')
for path in (root/'layout/Library/Application Support/FK3VN.bundle').rglob('Localizable.strings'):
    table={k:json.loads(val) for k,val in re.findall(r'^"(\w+)" = (".*");$',path.read_text('utf8'),re.M)}
    for key in ('get_dylib','get_rootless','get_roothide','restore_one','quit_confirm','update_installed','update_published','view_releases','open_telegram','licenses','fk_about'):
        assert table[key] and ('@'+json.dumps(table[key],ensure_ascii=False)) in read('FK3VNEmbedded.inc')
print('Release metadata, update links, privacy, quit guards and localized actions passed.')
