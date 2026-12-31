from pathlib import Path
import re,json
root=Path(__file__).resolve().parents[1]
def read(p):return p.read_text('utf8')
ctrl=read(root/'Plus/Core/K37WallpaperController.m')
home=read(root/'Plus/Core/K37HomeView.m')
theme=read(root/'Plus/Features/Season/LEMSeason.m')
menu=read(root/'FK3VNSettingsViewController.mm')
emb=read(root/'FK3VNEmbedded.inc')
assert 'row(@"k_wall", NO, nil, nil)' in menu and 'pushViewController:[K37WallpaperController new]' in menu
assert 'K37WallClear();' in menu and '[FBPPrefs.shared setBool:NO forKey:@"k37.wall.photo"]' in home
assert 'K37WallShade()' in theme and 'changedWall' in theme and 'K37RefreshVisibleGrounds(image)' in ctrl
assert 'pending!=ticket' in ctrl and 'K37BaseScene()' in ctrl and 'imageByClampingToExtent' in ctrl
assert 'loadFileRepresentationForTypeIdentifier:' in ctrl and 'requestAuthorization' not in ctrl
assert 'NSDataWritingAtomic' in ctrl and 'NSURLIsExcludedFromBackupKey' in ctrl
assert 'kCGImageSourceCreateThumbnailWithTransform' in ctrl and 'kCGImageSourceThumbnailMaxPixelSize' in ctrl
assert 'setBool:YES forKey:@"k37.globalTheme"' in ctrl
keys=set(re.findall(r'@"(k_wall\w*)"',ctrl))|{'k_wall_desc','k_globaltheme_desc','restore_one','fk_save','cancel','k_themes'}
tbs=list((root/'layout/Library/Application Support/FK3VN.bundle').glob('*.lproj/Localizable.strings'))
assert len(tbs)==10
for fn in tbs:
 vals={k:json.loads(v) for k,v in re.findall(r'^"(\w+)" = (".*");$',read(fn),re.M)}
 assert keys<=vals.keys(), (fn,keys-vals.keys())
 for k in keys:
  assert '@"'+k+'": @'+json.dumps(vals[k],ensure_ascii=False)+',' in emb,(fn,k)
print('PASS: photo controls, reset, global update, cache guards, photo picker, ten bundled/embedded languages')
