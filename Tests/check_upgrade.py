"""Local checks for the 1.20.1 settings, upstream integrations and language tables."""
import json, re
from pathlib import Path
root=Path(__file__).resolve().parents[1]
read=lambda name:next(root.rglob(name)).read_text('utf-8')
ui=read('FK3VNSettingsViewController.mm')
menu=ui.split('self.menuGroups = @[',1)[1].split('];',1)[0]
assert 'section_badge' not in ui and 'n_utilities' not in ui
assert menu.index('k_telegram')<menu.index('fk_about')
assert 'https://t.me/jtisvietnamrepo' in ui
profile=ui.split('*group_profile = @[',1)[1].split('];',1)[0]
for k in 'fk_fakeverified fk_fakeverifiedcolor n_badgehex n_size n_lift n_tick n_symbol'.split():
    assert '@"'+k+'"' in profile
assert 'K37Scene(self.scene.bounds.size,self.palette,YES)' in read('K37HomeView.m')
for name in ['FK3VNSettingsViewController.mm','FK3VNAboutViewController.mm','FBPAppIconController.m',
             'LEMWordsController.m','FBPDownloadManagerController.m']:
    assert 'K37ShowSectionHeader(self.tableView,' in read(name)
reference=None
embedded=read('FK3VNEmbedded.inc')
for tab in (root/'layout/Library/Application Support/FK3VN.bundle').glob('*.lproj/Localizable.strings'):
    pairs=re.findall(r'^"(\w+)" = (".*");$',tab.read_text('utf8'),re.M)
    values={k:json.loads(v) for k,v in pairs}
    assert len(values)==len(pairs)==658
    if reference is None:reference=set(values)
    assert set(values)==reference
    sub=embedded.split('@"'+tab.parent.stem+'": @{',1)[1].split('            },',1)[0]
    for k,t in pairs:assert '@"'+k+'": @'+t+',' in sub and values[k].strip(),(tab,k)
    assert values['confirm_like_named'].count('%@')==1
    if tab.parent.stem=='vi':
        assert values['section_manage']=='Quản lý và nhật ký'
        assert values['fk_personal']=='Giao diện và tiện ích'
        assert values['k_telegram_desc']=='Góp ý, báo lỗi và hỏi đáp'
        assert values['confirm_friend_request_action']=='Xác nhận'
        assert values['confirm_follow_action']=='Tiếp tục'
        assert values['n_flat']=='Danh sách thông báo đầy đủ'
status=read('K37NotificationStatus.m')
assert 'getNotificationSettingsWithCompletionHandler' in status
assert 'requestAuthorizationWithOptions' not in status and 'SecItemCopyMatching' not in status
assert 'K37KeyMuteCalls:@YES' not in read('FBPPrefs.m')
assert 'FBPRegisterFontsIn(FBPUserFontsDirectoryPath(), YES' in read('FBPFontHooks.xm')
icons=read('FBPAppIconController.m')
assert icons.count('[app setAlternateIconName:')==1
assert 'K37CheckIcon' not in icons and 'appicon.applied' not in icons
assert 'if (K37ChangingIcon) return;' in icons and '[previous isEqualToString:name]' in icons
assert 'setAlternateIconName:' not in icons.split('- (void)refreshK37Icon {')[1]
assert 'K37UserConfirmedStory()' in read('Tweak.xm')
assert '[target confirmAndMarkAsSeen]' in read('FBPStoryHooks.xm')
assert 'K37ActionReplaying' in read('FBPActionConfirm.mm') and 'K37ActionReplaying' in read('FBPConfirmHooks.xm')
assert 'FBPDownloadItemIsBroadcastingNow' in read('FBPReelsDownloader.xm') and 'FBPDownloadItemIsBroadcastingNow' in read('FK3VNFeedVideo.xm')
assert 'K37KeyMarketGroups' in read('FBPAdsHooks.xm') and 'K37KeyMarketPages' in read('FBPAdsHooks.xm')
print('1.20.1 UI, settings groups, opt-ins, guards, 10 x 658 translations and embedded resources passed.')
