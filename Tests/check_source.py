"""Structural smoke tests. Run on a host with Python 3, no Facebook data required."""
import json, re, plistlib
from pathlib import Path
root = Path(__file__).resolve().parents[1]
def read(name):
    return next(root.rglob(name)).read_text(encoding='utf8')
ui = read("FK3VNSettingsViewController.mm")
rows = re.findall(r'(?:row|toggle)\(@"(\w+)"',ui)
assert len(rows) == len(set(rows)) and len(rows)>=52
actions = re.findall(r'row\(@"(\w+)", NO, nil, nil\)',ui)
prefs=dict(re.findall(r'@"(\w+)":(FBPKey\w+|@"fk19\.\w+")',ui.split('- (NSString *)extraPreference:')[1].split('}[key]')[0]))
assert len(prefs)==23 and set(prefs)<=set(actions)
diagnostics=read('K37NotificationStatus.m')
registered=set(re.findall(r'@"(k_\w+)"',diagnostics.split('static NSArray<NSString *> *K37CheckKeys(void) {')[1].split('}',1)[0]))
assert registered=={'k_permission','k_bundleid','k_signing','k_service','k_push','k_bridge','k_share','k_ents'}
assert registered<=set(actions) and 'K37ShowCheck(self,key,self.notificationValues)' in ui
assert 'K37IsNotifyCheck(key)' in ui and 'K37AskPhotos(self,' in ui and 'K37TestNotice(self)' in ui
for key in actions:
    if key in registered: continue
    assert key in prefs or f'isEqualToString:@"{key}"' in ui,key
features = '\n'.join(p.read_text('utf8') for p in (root/'Plus/Features').rglob('*') if p.suffix in {'.m','.mm','.xm'})
for setting in re.findall(r'toggle\(@"\w+", (FBPKey\w+)\)',ui):
    consumers = features if setting not in {'FBPKeyNotifyUpdates','FBPKeyLogsKeep'} else read('FK3VNUpdates.m' if setting=='FBPKeyNotifyUpdates' else 'FK19Services.m')
    assert setting in consumers, setting
for file in ['FBPReelsDownloader.xm','FBPStoryDownloader.xm','FK3VNFeedVideo.xm']:
    assert 'FBPDownloadPresentPicker(' in read(file),file
assert 'exit(' not in ui
assert 'minimumPressDuration = 0.5' in read('FK3VNMenu.xm')
assert 'FK3VNSettingsViewController' in read('FBPSidebarHooks.xm')
assert 'NSJSONSerialization' not in read('Tweak.xm')
assert 'NSDocumentDirectory' not in read('FBPCacheCleaner.m')
assert 'NSPhotoLibraryAddUsageDescription' in read('FBPPhotoSave.m')
assert 'FK3VN_STANDALONE' in read('FK3VNPrefs.m')
assert 'FBPKeyFakeFollowers:@YES' not in read('FBPPrefs.m')
assert 'FBPKeyFakeVerifiedBadge:@YES' not in read('FBPPrefs.m')
for name in ['FK3VN','FK3VNPlus']:
    bundle = root/'layout/Library/Application Support'/f'{name}.bundle'
    assert plistlib.loads((bundle/'Info.plist').read_bytes())['CFBundleName']==name
langs=list((root/'layout/Library/Application Support/FK3VN.bundle').glob('*.lproj/Localizable.strings'))
assert len(langs)==10
embedded = read('FK3VNEmbedded.inc')
for p in langs:
    data = re.findall(r'^"(\w+)" = (".*");$',p.read_text('utf8'),re.M)
    strings = {key:json.loads(value) for key,value in data}
    assert len(strings)==len(data)
    for key in rows:
        assert strings[key] and key+'_desc' in strings, (p,key)
        assert '@'+json.dumps(strings[key],ensure_ascii=False) in embedded,(p,key)
    for q in ['ask','best','fast','small','1080','720','480']:
        assert strings['fk_quality_'+q]
print(f'{len(rows)} settings rows, {len(actions)} actions, {len(langs)} locales. Structural checks passed.')

core = read("FK3VNUpdates.m")+read("FK19Services.m")+read("FK19Playback.xm")
assert 'videoAutoAdvanceEnabled' in core and 'FK19Ended(' in core
for setting in list(prefs.values())+re.findall(r'toggle\(@"\w+", (@"fk19\.\w+")\)',ui):
    assert setting in features+core,setting
assert 'object_setIvar' not in read('FBPNotifListSort.xm')
assert 'HTTPShouldSetCookies=NO' in core and 'URLCredentialStorage=nil' in core
assert 'FK19InstallServices();' in read('FK3VNEntry.mm')
assert 'FK3VNReleaseRequest' in core and 'FBP_VERSION' in core
assert 'UIGlassEffect' in features and 'UIBlurEffectStyleSystemUltraThinMaterial' in features
assert '16.5:15.0' in read('Makefile')
for locale in langs:
    text=locale.read_text('utf8')
    for k in re.findall(r'FK3VNL\(@"(\w+)"\)',ui+core):
        assert f'"{k}" = ' in text,(locale,k)
    styles=re.findall(r'@"(\w+)"',read("LEMFrameArt.m").split('LEMFrameStyles(void)')[1].split('];')[0])
    for val in set(styles)-{'season'}:
        assert f'"nv_{val}" = ' in text,val
print('New choices, actions, frame labels, privacy and playback checks passed.')

# Reuse must leave the same icon and label column regardless of accessory.
assert 'cell.imageView.image = FK3VNMenuIcon(key)' not in ui
assert '[_tile.widthAnchor constraintEqualToConstant:27]' in ui and 'line.spacing=11;' in ui
assert 'self.choice.hidden=!value.length' in ui
assert ui.index('row(@"fk_manager"') < ui.index('row(@"k_photo_access"') < ui.index('*group_play = @[')
assert 'PHAccessLevelAddOnly' in diagnostics and 'PHAccessLevelReadWrite' not in diagnostics
assert 'PHAuthorizationStatusNotDetermined && K37HasAddDescription()' in diagnostics
assert 'SecItemCopyMatching' not in diagnostics and 'UNTimeIntervalNotificationTrigger' in diagnostics
story=read('FBPStoryDownloader.xm')
assert 'K37RefreshStory(' in story and 'epoch!=storyEpoch' in story and 'K37AwaitStory(' in story
assert 'button.userInteractionEnabled = YES' in story and 'K37StoryLayout(' in read('FBPStoryHooks.xm')
assert 'K37ResolveVariants(item,YES' in read('FBPDownloadVariants.m')
assert 'K37ResolveVariants(item,NO' in read('FBPDownloadVariants.m')
assert 'addObjectsFromArray:v.subviews' in read('FBPReelsDownloader.xm')
assert 'K37ActiveReel(&active)' in core and 'pendingSerial!=serial' in core

# Media test. Each optional selector must remain independent on mixed OS builds.
hdr = read("FBPHDRHooks.xm")
registered = re.findall(r'%init\((\w+)\)', hdr)
assert sorted(registered) == sorted(re.findall(r'%group (\w+)', hdr))
assert len(registered) == len(set(registered))
assert 'K37LegacyPlayerModes' in hdr and 'K37FloatStrength' in hdr
assert 'K37ScreenNowf' in hdr and 'K37ScreenNowd' in hdr
assert 'setBrightness:' not in hdr and 'setBrightness:' not in read("FBPOSNoticeHooks.xm")
reminder = read('FBPOSNoticeHooks.xm')
for suffix in ['OSPage', 'OSStrip', 'AppPage', 'AppStrip']:
    assert reminder.count('%init(K37' + suffix + ')') == 1
assert reminder.count('if (K37FilterAvailable(') == 4
assert 'K37InspectOptionalReminder(self)' in read('K37ThemeButtons.xm')
assert 'presenter.presentedViewController!=sheet' in reminder and 'sheet.isModalInPresentation' in reminder
assert 'K37IsUpgradeContainer(vc)' in reminder and 'FBPKeyHideOSNotice' in reminder
assert 'UIWindowLevelAlert' in hdr and 'K37ReminderSummary()' in read('FK19Services.m')
assert 'K37RenewVariant(retryVariant,refresh)' in story
assert 'K37RenewVariant(retryVariant,refresh)' in read('FBPReelsDownloader.xm')
assert 'K37RetryCompatible' in read('FBPDownloadVariants.m')
assert 'candidate.displayLabel.lowercaseString' in read('FBPDashManifest.m')
print('Independent HDR paths, reminders, quality and retry wiring passed.')

for key in ['k_latest', 'k_hide_cta', 'k_best_play', 'k_plate', 'k_titlefont', 'k_titlemode', 'k_titleshine', 'k_fall', 'k_welcome', 'k_countfeed', 'k_countgrey']:
    assert key in rows, key
assert 'K37CountLocal(bucket)' in read('FBPFeedHooks.xm')
assert 'K37CountGrey(view)' in read('FBPOLEDHooks.xm')
assert 'K37SessionCounts()' in read('FK19Services.m')
assert 'K37WelcomeFrom(self,YES)' in ui and 'K37WelcomeFrom(self,NO)' in ui
assert 'k37ExternalLaunch' in read('K37LatestFeed.xm')
assert 'FBPHasKnownFactory' in read('K37MessengerBar.xm')
assert 'height <= 0 || rung == best' in read('K37PlaybackQuality.xm')
print('Media feature checks passed.')
guide = read('K37WelcomeController.m')
assert 'UIAlertController' not in guide and 'UIModalPresentationOverFullScreen' in guide
for key in ['K37WelcomeEmblem()', 'K37Accent(YES)', 'k_guide_hide', 'k_guide_start', 'k_guide_menu',
            'K37GuideShown', 'K37GuideActive','hideGuide.on','contentLayoutGuide','frameLayoutGuide']:
    assert key in guide, key
assert 'com.kitsudo.k37face.guideSeen' not in ui
reel=read('FK19Playback.xm')
for key in ['videoPlaybackControllerDidFinishPlayback:', 'K37InstallFinishReel();', 'K37FinishedReel(self,player);',
            'K37HitAllowed', 'K37ContainingPager', 'K37OnPage', 'K37CanScheduleReel', 'K37NextOffset',
            'K37SamePage','K37ReelDestination','UIApplicationWillResignActiveNotification']:
    assert key in reel,key
assert 'K37ReelReport()' in read('FK19Services.m')
assert 'K37FinishReel' not in read('LEMExtras.xm')
print('K37Face welcome and native Reels completion wiring passed.')
