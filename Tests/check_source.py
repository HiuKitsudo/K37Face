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
assert len(prefs)==20 and set(prefs)<=set(actions)
for key in actions:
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
assert len(langs)==6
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
