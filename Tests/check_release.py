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
transport = read('Plus/Core/FK3VNUpdates.m')
release_ui = read('Plus/Core/K37ReleaseView.m')
src = transport + '\n' + release_ui
ui = read('FK3VNSettingsViewController.mm')
home = read('Plus/Core/K37HomeView.m')
util = read('FK3VNUIUtils.m')
assert set(re.findall(r'https://[^"]+', src)) == {
    'https://api.github.com/repos/HiuKitsudo/K37Face/releases/latest',
    'https://github.com/HiuKitsudo/K37Face/releases/latest',
    'https://t.me/jtisvn'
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
quit_section=ui.split('- (void)quitImmediately {')[1].split('- (void)openMenuItem:')[0]
assert 'UIAlertController' not in quit_section and 'UIAlertAction' not in quit_section
assert quit_section.index('[FBPPrefs.shared commit]') < quit_section.index('FK3VNCloseFacebook(host)')
assert 'nav.isBeingDismissed' in quit_section and 'host.presentedViewController!=nav' in quit_section
about=read('FK3VNAboutViewController.mm')
assert 'FK3VNLicense.inc' in about
assert not any(s in about+src+ui for s in ('HiuKitsudo/FK3VN', 'open_telegram','fk_sources'))
assert ui.count('https://t.me/jtisvietnamrepo')==1
assert 'jtisvietnamrepo' not in about
assert 'jtisvietnamrepo' not in release_ui and 'https://t.me/jtisvn"' not in ui
assert 'if (FKNewer(info)) K37Offer(page,info,manual);' in transport
assert 'else if (manual) K37Toast(page,FK3VNL(@"n_current"));' in transport
assert 'status==404 ? @"no_release" : @"n_update_error"' in transport
assert 'FKString(raw[@"body"],65536)' in transport and 'substringWithRange:' not in transport
assert 'K37ReleaseView(version,FKString(info[@"body"],65536))' in transport
assert 'alertControllerWithTitle:' not in transport and 'if (visibleRelease) return;' in transport
assert release_ui.count('FK3VNOpenURL(')==2
for method,dest in [('github','K37GitHubRelease'),('telegram','K37TelegramRelease')]:
    assert ('- (void)'+method+' { FK3VNOpenURL('+dest+'); }') in release_ui
    assert ('selector:@selector('+method+')]') in release_ui
for name in ['k_update_github','k_update_telegram','k_later','k_update_version','k_update_empty','k_update_notes']:
    assert 'FK3VNL(@"'+name+'")' in release_ui
for marker in ['UIModalPresentationFullScreen','K37Badge(23)','K37Badge(42)','UIAccessibilityAnnouncementNotification',
               'UIScrollView','safeAreaLayoutGuide','UIContentSizeCategoryIsAccessibilityCategory','[self.content addArrangedSubview:self.dock]',
               'dismissViewControllerAnimated:', 'K37RemoveStatus(root)', 'selector:@selector(later)']:
    assert marker in release_ui,marker
assert 'K37ProductMark()' in home and 'K37ProductMark()' in util
assert 'K37FBMark' in util and 'K37PlusMark' in util
assert release_ui.index('k_update_github')<release_ui.index('k_update_telegram')<release_ui.index('k_later')
import base64,struct
plus=root/'layout/Library/Application Support/FK3VNPlus.bundle'
for asset,size in [('logo.png',120),('logo@2x.png',240),('logo@3x.png',360)]:
    data=(plus/asset).read_bytes()
    assert data[:8]==b'\x89PNG\r\n\x1a\n' and struct.unpack_from('>IIBB',data,16)==(size,size,8,6)
embedded_logo=re.search(r'@"logo": @"([^"]+)"',read('Plus/Core/FBPEmbeddedAssets.inc'))[1]
assert base64.b64decode(embedded_logo,validate=True)==(plus/'logo@3x.png').read_bytes()
print('Release view, update status, download targets and three icon scales passed.')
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
assert len(tables)==10
assert all(t['k_update_version'].count('%@')==1 for t in tables.values())
assert tables['vi']['n_available']=='Đã có bản cập nhật'
assert tables['vi']['n_current']=='Bạn đang dùng phiên bản mới nhất.'
assert [tables['vi'][k] for k in ['k_update_github','k_update_telegram','k_later']]==['Tải từ GitHub','Tải từ Telegram','Để sau']
def fold(s):
    return ''.join(c for c in unicodedata.normalize('NFD',s.lower().replace('đ','d')) if not unicodedata.combining(c))
for q,k in [('tai tin','download_story'),('AN DANH','anonymous_stories'),('đen oled','fk_oled'),('cap nhat','n_check')]:
    hay=fold(tables['vi'][k]+' '+tables['vi'][k+'_desc'])
    assert all(word in hay for word in fold(q).split()),(q,hay)
print('Release metadata, update handling, localization, search terms and quit guards passed.')
