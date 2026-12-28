"""Cross-check the K37Face release, localized menu and update transport."""
from pathlib import Path
import json
import plistlib
import re
import unicodedata

root = Path(__file__).resolve().parents[1]
def read(path):
    return (root/path).read_text('utf8')

make = read('Makefile')
version = re.search(r'^Version: (\d+\.\d+\.\d+)$', read('control'), re.M).group(1)
assert 'Name: K37Face\n' in read('control') and 'Package: com.kitsudo.fk3vn\n' in read('control')
assert f'@"{version}"' in make and 'TWEAK_NAME = K37Face' in make
assert '$(FK3VN_FILES)' not in make and '$(K37Face_FILES)' in make
assert (root/'K37Face.plist').is_file() and not (root/'FK3VN.plist').exists()
for name in ['FK3VN', 'FK3VNPlus']:
    data = plistlib.loads((root/f'layout/Library/Application Support/{name}.bundle/Info.plist').read_bytes())
    assert data['CFBundleVersion'] == data['CFBundleShortVersionString'] == version
for name in [f'K37Face-{version}-Rootless.deb', f'K37Face-{version}-RootHide.deb', 'K37Face.dylib', f'K37Face-{version}-Source.zip']:
    assert name in read('README.md')
src = read('Plus/Core/FK3VNUpdates.m')
ui = read('FK3VNSettingsViewController.mm')
home = read('Plus/Core/K37HomeView.m')
util = read('FK3VNUIUtils.m')
assert set(re.findall(r'https://[^"]+', src)) == {
    'https://api.github.com/repos/HiuKitsudo/K37Face/releases/latest',
    'https://github.com/HiuKitsudo/K37Face/releases/latest'
}
for term in ('tag_name','draft','prerelease','body','FBPKeyNotifyUpdates','FBPKeyLastNotifiedVersion',
             'FK19Compare','static BOOL launched','if (checking) return;', 'HTTPShouldSetCookies=NO',
             'URLCredentialStorage=nil','HTTPCookieStorage=nil','reply(nil)','524288','FK3VNChecking'):
    assert term in src, term
assert 'manifest' not in src and 'FK3VNScheduleUpdates' not in src
assert 'FK3VNCheckIfDue();' in read('Plus/Core/FK19Services.m')
assert 'FK3VNCheckNow(self)' in ui and ui.count('[self showUpdateDot:cell]') == 2
assert 'n_feedurl' not in ui and 'fk19.feedURL' not in src
assert 'UIApplicationDidEnterBackgroundNotification' in util
assert util.count('exit(EXIT_SUCCESS)') == 1
assert util.index('app.applicationState!=UIApplicationStateBackground') < util.index('exit(EXIT_SUCCESS)')
quit_section=ui.split('- (void)askToQuit {')[1].split('- (void)openMenuItem:')[0]
assert quit_section.count('[alert addAction:') == 2 and 'UIAlertControllerStyleAlert' in quit_section
about=read('FK3VNAboutViewController.mm')
assert 'FK3VNLicense.inc' in about
assert not any(s in about+src+ui for s in ('HiuKitsudo/FK3VN', 'open_telegram','fk_sources'))
assert ui.count('https://t.me/jtisvietnamrepo')==1
assert 'jtisvietnamrepo' not in about
keys_new = {'k_telegram','k_telegram_desc','k_live','k_seen_title','k_seen_message','k_seen_done','k_seen_detail'}
keys = set(re.findall(r'FK3VNL\(@"(\w+)"\)', ui+home+about+src))
keys.update(keys_new)
keys.update("confirm_"+k+"_title" for k in "like comment share post follow friend_request report message".split())
keys.update('restore_one quit_confirm licenses fk_about k_notify k_notify_desc no_release n_update_error'.split())
keys.update(f'k_theme{i}' for i in range(6))
assert 'k_quick' not in home and 'kq_' not in home
tables = {}
embedded=read('FK3VNEmbedded.inc')
for path in (root/'layout/Library/Application Support/FK3VN.bundle').rglob('Localizable.strings'):
    table={k:json.loads(val) for k,val in re.findall(r'^"(\w+)" = (".*");$',path.read_text('utf8'),re.M)}
    tables[path.parent.stem]=table
    for key in keys:
        assert table.get(key) and ('@"'+key+'": @'+json.dumps(table[key],ensure_ascii=False)) in embedded,(path,key)
    assert len(set(table[f'k_theme{i}'] for i in range(6))) == 6
    assert not any('FK3VN' in value for value in table.values())
assert len(tables)==6
def fold(s):
    return ''.join(c for c in unicodedata.normalize('NFD',s.lower().replace('đ','d')) if not unicodedata.combining(c))
for q,k in [('tai tin','download_story'),('AN DANH','anonymous_stories'),('đen oled','fk_oled'),('cap nhat','n_check')]:
    hay=fold(tables['vi'][k]+' '+tables['vi'][k+'_desc'])
    assert all(word in hay for word in fold(q).split()),(q,hay)
print('Release metadata, update handling, localization, search terms and quit guards passed.')
