"""K37Face gallery, wallpaper and Story reactions: pre-build checks."""
from pathlib import Path
import json, re
root=Path(__file__).resolve().parents[1]
def read(p):return (root / p).read_text('utf8')
home=read('Plus/Core/K37HomeView.m')
ctrl=read('Plus/Core/K37WallpaperController.m')
ui=read('FK3VNSettingsViewController.mm')
gallery=read('Plus/Core/K37Gallery.m')
assert ui.index('row(@"k_gallery"') < ui.index('row(@"k_wall"')
assert 'UISegmentedControl' not in ctrl and 'k_wall_remove' not in ctrl
assert 'constraintEqualToConstant:182' not in ctrl and 'previewRatio' in ctrl
assert 'K37UpdateStoryHeart(self.view)' in read('Plus/Features/Stories/FBPStoryHooks.xm')
assert not any(k in gallery for k in ('NSURLSession','sendActionsForControlEvents','NSURLConnection'))
assert 'K37ApplyStyle(K37CurrentStyle(),YES)' in gallery
assert all('@"season" forKey:FBPKeyLem'+s in home for s in ('Frame','Plate'))
assert len(re.findall(r'\{0x[0-9A-F]{6},',home)) == 35
idx=gallery.split('NSArray *groups=',1)[1].split(';',1)[0]
assert sorted(map(int,re.findall(r'@(\d+)',idx)))==list(range(35))
assert 'MIN(610' in gallery and 'floor((w-20)/3)' in gallery
art=read('Plus/Features/Season/LEMSeasonArt.inc')
for name in re.findall(r'@"(\w+)"',home.split('@"bg-" stringByAppendingString:@[',1)[1].split(']',1)[0]):
    assert '@"bg-'+name+'"' in art
tabs={}
for path in (root/'layout/Library/Application Support/FK3VN.bundle').glob('*.lproj/Localizable.strings'):
    tabs[path.parent.stem]={k:json.loads(v) for k,v in re.findall(r'^"(\w+)" = (".*");$',path.read_text('utf8'),re.M)}
assert set(tabs)==set('vi en th ar id zh-Hans tr ja de ru'.split())
for code,t in tabs.items():
    assert t.keys()==tabs['en'].keys()
    assert len({t['k_theme'+str(i)] for i in range(35)})==35
    assert all(t.get(k) for k in re.findall(r'@"(k_\w+)"',gallery))
    assert 'k_wall_remove' not in t and 'k_wall_photo' not in t
    if code in ('tr','ja','de','ru'):
        assert sum(v!=tabs['en'][k] for k,v in t.items())>550
    for k,v in t.items():
        assert re.findall(r'%l?[d@]',v)==re.findall(r'%l?[d@]',tabs['en'][k]),(code,k)
print('PASS gallery, 35 styles, 10 languages, local hearts and wallpaper editor')
